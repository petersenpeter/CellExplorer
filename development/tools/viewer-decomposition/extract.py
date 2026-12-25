"""Lift first-level nested functions of a MATLAB file into files of a package.

usage: extract.py <source.m> <package.name> <name,name,...> [--dry]
example: extract.py +ce/+ui/+neuroscope/createViewer.m ce.ui.neuroscope.diagnostics performTestSuite,benchmarkStream

Each function becomes <package>/<name>.m with the state object `app` as its first
argument. Its calls to functions that stay nested become app.fn.<name>(...), and the
app.fn table in the source file is regenerated. Calls to the moved functions are
rewritten everywhere. Stops without writing when a case needs a decision by hand.
"""
import sys,os,re,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from mscope import *
OBJ='app'
src_path,pkg,names=sys.argv[1],sys.argv[2],sys.argv[3].split(',')
dry='--dry' in sys.argv
root=os.getcwd()
pkg_dir=os.path.join(root,*['+'+p for p in pkg.split('.')])
src=open(src_path,encoding='utf-8',errors='surrogateescape').read()
toks=lex(src); funcs=structure(toks); top=funcs[0]
first={f.name:f for f in funcs if f.parent is top}
E=set(names)
for n in E: assert n in first, f'{n} is not a first-level nested function'

def owner(t):
    f=t.funcs
    while f is not None and f.parent is not top and f is not top: f=f.parent
    return f      # first-level nested function, or top

edits=[]   # (pos, length, text, owner)
problems=[]
N=len(toks)
for i,t in enumerate(toks):
    own=owner(t)
    inE = own is not top and own.name in E
    if t.kind=='hdr' and t.funcs is own and inE and t.text==own.name and toks[i-1].text in ('function','='):
        nxt=toks[i+1]
        if nxt.text=='(' and nxt.line==t.line:
            edits.append((nxt.pos+1,0,OBJ+('' if toks[i+2].text==')' else ','),own))
        else:
            edits.append((t.pos+len(t.text),0,'('+OBJ+')',own))
        continue
    if t.kind!='id' or t.field or t.text not in first: continue
    name=t.text
    if own is not top and own.name==name: problems.append(f'{t.line}: recursive use of {name}'); continue
    target_in_E = name in E
    if not inE and not target_in_E: continue          # nested -> nested: unchanged
    # a local variable or argument of the same name hides the function
    f=t.funcs; hidden=False
    while f is not None and f is not top:
        if name in f.ins or name in f.outs: hidden=True
        f=f.parent
    if hidden: problems.append(f'{t.line}: {name} is hidden by an argument'); continue
    prev=toks[i-1]; nxt=toks[i+1] if i+1<N else None
    is_handle = prev.kind=='op' and prev.text=='@' and prev.pos+1==t.pos
    has_paren = nxt is not None and nxt.text=='(' and nxt.pos==t.pos+len(name)
    if not is_handle and not has_paren and nxt is not None and not nxt.stmt_start:
        if nxt.kind!='op' or nxt.text in ('=','.','(','{'):
            problems.append(f'{t.line}: unexpected token after {name}: {nxt.text!r}')
            continue
    if target_in_E:
        q=pkg+'.'+name
        if is_handle: edits.append((prev.pos,1+len(name),f'@(varargin) {q}({OBJ},varargin{{:}})',own))
        elif has_paren:
            edits.append((t.pos,len(name),q,own))
            edits.append((nxt.pos+1,0,OBJ+('' if toks[i+2].text==')' else ','),own))
        else: edits.append((t.pos,len(name),f'{q}({OBJ})',own))
    else:
        if is_handle: edits.append((prev.pos,1+len(name),f'{OBJ}.fn.{name}',own))
        elif has_paren: edits.append((t.pos,len(name),f'{OBJ}.fn.{name}',own))
        else: edits.append((t.pos,len(name),f'{OBJ}.fn.{name}()',own))
# assignment to a name that is a nested function, inside an extracted function
for n in E:
    f=first[n]
    asg=assigned_names(toks,lambda t,f=f: owner(t) is f and t.kind!='hdr')
    for a in asg:
        if a in first: problems.append(f'{n}: assigns a variable named like the function {a}')
if problems:
    print('PROBLEMS:'); [print('  ',p) for p in problems]; sys.exit(1)

def apply(text,base,eds):
    out=[]; last=0
    for pos,ln,new,_ in sorted(eds,key=lambda e:(e[0],e[1])):
        out.append(text[last:pos-base]); out.append(new); last=pos-base+ln
    out.append(text[last:]); return ''.join(out)

written=[]
for n in names:
    f=first[n]
    ls=src.rfind('\n',0,f.start_pos)+1               # start of the function line
    indent=f.start_pos-ls
    body=apply(src[f.start_pos:f.end_pos],f.start_pos,[e for e in edits if e[3] is f])
    lines=body.split('\n')
    lines=[l[indent:] if l[:indent].strip()=='' else l for l in lines]
    help_=[f'%{n.upper()} NeuroScope2 viewer function.',
           '% app: ce.ui.neuroscope.ViewerState of the viewer. Functions still nested in',
           '% ce.ui.neuroscope.createViewer are called as app.fn.<name>.']
    if not (len(lines)>1 and lines[1].lstrip().startswith('%')): lines[1:1]=help_
    written.append((os.path.join(pkg_dir,n+'.m'),'\n'.join(lines)+'\n'))

# remaining file: drop the extracted slices (whole lines, and one blank line after)
remaining=apply(src,0,[e for e in edits if e[3] is top or e[3].name not in E])
# positions shifted by edits: recompute slices by re-lexing the edited text
toks2=lex(remaining); funcs2=structure(toks2); first2={f.name:f for f in funcs2 if f.parent is funcs2[0]}
cuts=[]
for n in names:
    f=first2[n]
    ls=remaining.rfind('\n',0,f.start_pos)+1
    le=remaining.find('\n',f.end_pos); le=len(remaining) if le<0 else le+1
    assert remaining[ls:f.start_pos].strip()=='' and remaining[f.end_pos:le].strip()=='', n
    nl=remaining.find('\n',le)
    if nl>=0 and remaining[le:nl].strip()=='': le=nl+1
    cuts.append((ls,le))
out=[]; last=0
for a,b in sorted(cuts): out.append(remaining[last:a]); last=b
out.append(remaining[last:]); remaining=''.join(out)

# app.fn table: every nested function that files of the package tree call
used=set()
scan_root=os.path.join(root,'+ce','+ui','+neuroscope')
texts=dict(written)
for dp,dn,fn in os.walk(scan_root):
    for fname in fn:
        p=os.path.join(dp,fname)
        if not fname.endswith('.m') or os.path.abspath(p)==os.path.abspath(src_path) or p in texts: continue
        texts[p]=open(p,encoding='utf-8',errors='surrogateescape').read()
# Files lifted out earlier reach the functions moved now as app.fn.<name>: call them directly
updated=[]
def direct(m):
    q=pkg+'.'+m.group(1)
    if m.group(2) is None: return f'@(varargin) {q}({OBJ},varargin{{:}})'
    rest=m.group(3).lstrip()
    return f'{q}({OBJ}'+('' if rest==')' else ',')+rest
pattern=re.compile(r'\b'+OBJ+r'\.fn\.('+'|'.join(map(re.escape,names))+r')\b(\()?(?(2)(\s*\S))')
written_paths={p for p,_ in written}
for p in list(texts):
    if p in written_paths: continue
    tx=pattern.sub(direct,texts[p])
    if tx!=texts[p]: texts[p]=tx; updated.append(p)
for p,tx in texts.items(): used|=set(re.findall(r'\b'+OBJ+r'\.fn\.(\w+)',tx))
toks3=lex(remaining); funcs3=structure(toks3); first3={f.name for f in funcs3 if f.parent is funcs3[0]}
missing=sorted(used-first3)
assert not missing, f'app.fn names that are not nested functions: {missing}'
entries=sorted(used,key=str.lower)
block=['% BEGIN app.fn (generated): nested functions called by viewer functions in their own files',
       OBJ+'.fn = struct( ...']
row=[]
for k,e in enumerate(entries):
    row.append(f"'{e}',@{e}")
    if len(', '.join(row))>70 or k==len(entries)-1:
        block.append('    '+', '.join(row)+(');' if k==len(entries)-1 else ', ...')); row=[]
block.append('% END app.fn')
m=re.search(r'% BEGIN app\.fn.*?% END app\.fn',remaining,flags=re.S)
if m: remaining=remaining[:m.start()]+'\n'.join(block)+remaining[m.end():]
else:
    anchor=OBJ+' = ce.ui.neuroscope.ViewerState;\n'
    assert remaining.count(anchor)==1
    remaining=remaining.replace(anchor,anchor+'\n'.join(block)+'\n')
print(f'extracted {len(names)} functions, {sum(t.count(chr(10)) for _,t in written)} lines; app.fn has {len(entries)} entries')
print('remaining lines:',remaining.count('\n')+1,'(was',src.count('\n')+1,')')
if updated: print('calls updated in:',', '.join(os.path.relpath(p,root) for p in updated))
if not dry:
    os.makedirs(pkg_dir,exist_ok=True)
    for p,t in written:
        assert not os.path.exists(p), p
        open(p,'w',encoding='utf-8',errors='surrogateescape').write(t)
    for p in updated: open(p,'w',encoding='utf-8',errors='surrogateescape').write(texts[p])
    open(src_path,'w',encoding='utf-8',errors='surrogateescape').write(remaining)
