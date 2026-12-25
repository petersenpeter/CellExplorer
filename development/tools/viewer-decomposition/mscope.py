"""Scope analysis for a MATLAB file with nested functions (enough of a lexer for that).

usage: mscope.py <source.m>
Lists the variables of the main function that its nested functions also use, and
the nested functions whose arguments hide one of them. Used by tostate.py and
extract.py. Run all three from the repository root.
"""
import re, sys, collections

OPEN = {'if','for','parfor','while','switch','try','function'}

class Tok:
    __slots__=('kind','text','pos','line','depth','field','stmt_start','funcs')
    def __repr__(s): return f'{s.kind}:{s.text}@{s.line}'

def lex(src):
    toks=[]; i=0; n=len(src); line=1; depth=0
    prev_sig=None            # previous significant token (same statement or not)
    at_line_start=True; in_block_comment=0
    stmt_start=True
    def add(kind,text,pos):
        nonlocal prev_sig, stmt_start
        t=Tok(); t.kind=kind; t.text=text; t.pos=pos; t.line=line; t.depth=depth
        t.field = (kind=='id' and prev_sig is not None and prev_sig.kind=='op' and prev_sig.text=='.' and prev_sig.pos+1==pos)
        t.stmt_start=stmt_start; t.funcs=None
        toks.append(t); prev_sig=t; stmt_start=False
        return t
    while i<n:
        c=src[i]
        if at_line_start:
            m=re.match(r'[ \t]*%\{[ \t]*(?=\r?\n|$)',src[i:])
            if m: in_block_comment+=1
            m2=re.match(r'[ \t]*%\}[ \t]*(?=\r?\n|$)',src[i:])
            if in_block_comment:
                if m2: in_block_comment-=1
                j=src.find('\n',i); j=n if j<0 else j
                i=j; at_line_start=False; continue
        at_line_start=False
        if c=='\n':
            line+=1; i+=1; at_line_start=True
            if depth==0: stmt_start=True
            continue
        if c in ' \t\r': i+=1; continue
        if c=='%':
            j=src.find('\n',i); i=n if j<0 else j; continue
        if src.startswith('...',i):
            j=src.find('\n',i); j=n if j<0 else j
            line+=1; i=j+1; at_line_start=True; continue   # continuation: statement goes on
        if c=="'":
            prevc=src[i-1] if i>0 else '\n'
            if prevc.isalnum() or prevc in "_)]}'.":
                add('op',"'",i); i+=1; continue
            j=i+1
            while True:
                k=src.find("'",j)
                assert k>=0, f'unterminated string at line {line}'
                if src.startswith("''",k): j=k+2; continue
                break
            assert '\n' not in src[i:k], f'string spans lines at {line}: {src[i:i+60]!r}'
            add('str',src[i:k+1],i); i=k+1; continue
        if c=='"':
            j=i+1
            while True:
                k=src.find('"',j)
                assert k>=0
                if src.startswith('""',k): j=k+2; continue
                break
            assert '\n' not in src[i:k], f'dq string spans lines at {line}'
            add('str',src[i:k+1],i); i=k+1; continue
        m=re.match(r'[A-Za-z_]\w*',src[i:])
        if m:
            add('id',m.group(0),i); i+=len(m.group(0)); continue
        m=re.match(r'(\d+\.?\d*|\.\d+)([eEdD][+-]?\d+)?[ij]?',src[i:])
        if m and (c.isdigit() or (c=='.' and i+1<n and src[i+1].isdigit())):
            add('num',m.group(0),i); i+=len(m.group(0)); continue
        if c in '([{': add('op',c,i); depth+=1; i+=1; continue
        if c in ')]}': depth-=1; add('op',c,i); i+=1; continue
        if c in ';,':
            add('op',c,i); i+=1
            if depth==0: stmt_start=True
            continue
        two=src[i:i+2]
        if two in ('==','~=','<=','>=','&&','||','.*','./','.^','.\\',".'"):
            add('op',two,i); i+=2; continue
        add('op',c,i); i+=1
    return toks

class Func:
    def __init__(s,name,ins,outs,parent,start_line):
        s.name=name; s.ins=ins; s.outs=outs; s.parent=parent; s.start_line=start_line; s.end_line=None; s.children=[]
        s.start_pos=None; s.end_pos=None
    def shadows(s,name):
        f=s
        while f is not None and f.parent is not None:   # the top function's args are its own variables
            if name in f.ins or name in f.outs: return True
            f=f.parent
        return False
    def path(s):
        return (s.parent.path()+'/' if s.parent else '')+s.name

def structure(toks):
    """Assign each token its enclosing function; return list of functions."""
    funcs=[]; stack=[]   # stack of ('function',Func) or ('block',kw)
    cur=None; i=0; N=len(toks)
    while i<N:
        t=toks[i]
        if t.kind=='id' and not t.field and t.depth==0:
            if t.text=='function' and t.stmt_start:
                # parse header up to end of line
                j=i+1; hdr=[]
                while j<N and toks[j].line==t.line: hdr.append(toks[j]); j+=1
                texts=[h.text for h in hdr]
                outs=[]; rest=hdr
                if '=' in texts:
                    k=texts.index('=')
                    outs=[h.text for h in hdr[:k] if h.kind=='id']; rest=hdr[k+1:]
                name=rest[0].text
                ins=[h.text for h in rest[1:] if h.kind=='id']
                f=Func(name,ins,outs,cur,t.line); f.start_pos=t.pos
                if cur: cur.children.append(f)
                funcs.append(f); stack.append(('function',f)); cur=f
                t.funcs=cur
                for h in hdr: h.funcs=cur; h.kind = 'hdr' if h.kind=='id' else h.kind
                i=j; continue
            if t.text in OPEN and t.text!='function':
                stack.append(('block',t.text))
            elif t.text=='end':
                kind,obj=stack.pop()
                if kind=='function':
                    obj.end_line=t.line; obj.end_pos=t.pos+3
                    t.funcs=obj; cur=obj.parent; i+=1; continue
        t.funcs=cur; i+=1
    assert not stack, stack
    return funcs

def assigned_names(toks, pred):
    """Names assigned (statement-level '=' target, incl. indexed/field targets and [a,b]=) in tokens selected by pred."""
    out=collections.Counter(); N=len(toks); i=0
    while i<N:
        t=toks[i]
        if t.stmt_start and pred(t):
            # gather statement tokens until next stmt_start
            j=i+1
            while j<N and not toks[j].stmt_start: j+=1
            st=toks[i:j]
            # find top-level '=' (depth equal to t.depth)
            eq=next((k for k,s in enumerate(st) if s.kind=='op' and s.text=='=' and s.depth==t.depth),None)
            if st and st[0].kind=='id' and st[0].text in ('for','parfor') and eq is not None:
                if st[1].kind=='id': out[st[1].text]+=1
            elif eq is not None:
                lhs=st[:eq]
                if lhs and lhs[0].kind=='op' and lhs[0].text=='[':
                    for s in lhs:
                        if s.kind=='id' and not s.field and s.depth==t.depth+1: out[s.text]+=1
                elif lhs and lhs[0].kind=='id' and lhs[0].text not in OPEN and lhs[0].text not in ('elseif','case','return','else'):
                    out[lhs[0].text]+=1
            i=j
        else: i+=1
    return out

if __name__=='__main__':
    path=sys.argv[1]
    src=open(path,encoding='utf-8',errors='surrogateescape').read()
    toks=lex(src); funcs=structure(toks)
    top=funcs[0]
    print('functions:',len(funcs),'top:',top.name,top.start_line,top.end_line)
    outer_assigned=assigned_names(toks,lambda t:t.funcs is top)
    for a in top.ins+top.outs: outer_assigned[a]+=0
    nested_assigned=assigned_names(toks,lambda t:t.funcs is not top)
    use=collections.defaultdict(collections.Counter)
    for t in toks:
        if t.kind=='id' and not t.field and t.funcs is not top and t.text in outer_assigned:
            if not t.funcs.shadows(t.text): use[t.text][t.funcs.path()]+=1
    print('\nouter-assigned names used in nested functions (unshadowed):')
    for name in sorted(outer_assigned, key=lambda k:-sum(use[k].values())):
        tot=sum(use[name].values())
        if tot==0: continue
        fl=', '.join(f'{k.split("/",1)[-1]}:{v}' for k,v in use[name].most_common(4))
        print(f'  {name:26s} uses={tot:5d} in {len(use[name]):3d} funcs  nested-assign={nested_assigned.get(name,0):4d}  [{fl}]')
    print('\nouter-assigned names NOT used in nested functions:', sorted(n for n in outer_assigned if sum(use[n].values())==0))
    # shadowing report
    print('\nfunctions shadowing an outer name via arguments:')
    for f in funcs[1:]:
        sh=[a for a in f.ins+f.outs if a in outer_assigned]
        if sh: print('  ',f.path(),f.start_line,sh)
