#!/usr/bin/env python3
"""gdpatch.py FILE [--del a,b,c] [--after NAME] < new functions
Replaces whole top-level functions (with the comment lines right above them) by name.
Functions that don't exist yet are put after NAME, or at the end."""
import re,sys
a=sys.argv[1:]; path=a[0]; dels=[]; after=None
if '--del' in a: dels=a[a.index('--del')+1].split(',')
if '--after' in a: after=a[a.index('--after')+1]
src=open(path).read().split('\n')
FN=re.compile(r'^(?:static )?func (\w+)\(')
def blocks(lines):
    """[(name|None, [lines])] - a function block runs until the next unindented non-blank line."""
    out=[]; cur=[]; i=0
    while i<len(lines):
        m=FN.match(lines[i])
        if m:
            # take comments directly above
            head=[]
            while cur and (cur[-1].startswith('##') or cur[-1].startswith('@')): head.insert(0,cur.pop())
            if cur: out.append((None,cur)); cur=[]
            b=head+[lines[i]]; i+=1
            while i<len(lines) and (lines[i]=='' or lines[i][0] in '\t)'): b.append(lines[i]); i+=1
            while b and b[-1]=='': b.pop()
            out.append((m.group(1),b))
        else: cur.append(lines[i]); i+=1
    if cur: out.append((None,cur))
    return out
old=blocks(src); new=blocks(sys.stdin.read().split('\n')) if not sys.stdin.isatty() else []
names=[n for n,_ in old]
for n in dels:
    if n not in names: sys.exit(f'no function {n} to delete')
    old=[(m,b) for m,b in old if m!=n]
extra=[]
pend=[]
for n,b in new:
    if n is None:
        t=[l for l in b if l.strip()]
        pend+=t; continue
    hit=[i for i,(m,_) in enumerate(old) if m==n]
    if hit:
        old[hit[0]]=(n,b); print('replaced',n)
        have=open(path).read()
        pend=[l for l in pend if l not in have]
        if pend: old.insert(hit[0],(None,pend)); print('  + text before it:',pend[0][:50])
    else:
        extra.append((n,(pend+[''] if pend else [])+b)); print('added',n)
    pend=[]
if extra:
    at=len(old)
    if after: at=[i for i,(m,_) in enumerate(old) if m==after][0]+1
    old[at:at]=extra
out=[]
for n,b in old:
    bb=list(b)
    while bb and bb[0]=='': bb.pop(0)
    while bb and bb[-1]=='': bb.pop()
    if not bb: continue
    if out:
        isf = n is not None or out_prev is not None
        out += ['',''] if isf else ['']
    out+=bb; out_prev=n
open(path,'w').write('\n'.join(out)+'\n')
