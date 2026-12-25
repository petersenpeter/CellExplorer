"""Rewrite shared closure variables of a nested-function file as properties of one handle object.

usage: tostate.py <source.m> <output.m> <object> <name,name,...>
Every use of a listed variable becomes <object>.<name>, except where a nested
function has an argument of that name. The result is checked to give the source
back when the rename is undone. Find the names to list with: mscope.py <source.m>
"""
import sys,re,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from mscope import *
src_path,out_path,obj=sys.argv[1],sys.argv[2],sys.argv[3]; names=set(sys.argv[4].split(','))
src=open(src_path,encoding='utf-8',errors='surrogateescape').read()
toks=lex(src); funcs=structure(toks); top=funcs[0]
assert not [t for t in toks if t.kind in('id','hdr') and t.text==obj], 'object name already used'
# anonymous-function parameters must not shadow a shared name
for i,t in enumerate(toks):
    if t.kind=='op' and t.text=='@' and toks[i+1].text=='(':
        j=i+2
        while toks[j].text!=')':
            assert not (toks[j].kind=='id' and toks[j].text in names), ('anonymous parameter shadows',toks[j].text,t.line)
            j+=1
out=[]; last=0; count={}
for t in toks:
    if t.kind=='id' and t.text in names and not t.field:
        if t.funcs is not top and t.funcs.shadows(t.text): continue
        out.append(src[last:t.pos]); out.append(obj+'.'+t.text); last=t.pos+len(t.text)
        count[t.text]=count.get(t.text,0)+1
out.append(src[last:])
res=''.join(out)
open(out_path,'w',encoding='utf-8',errors='surrogateescape').write(res)
print('renamed:',sum(count.values()),dict(sorted(count.items(),key=lambda kv:-kv[1])))
# reversibility: undoing the textual rename must give the original
rev=re.sub(r'(?<![\w.])'+re.escape(obj)+r'\.('+'|'.join(sorted(names))+r')\b',r'\1',res)
print('reversible:',rev==src)
