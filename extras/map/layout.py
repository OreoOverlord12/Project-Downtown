"""Reads and writes creekside.json so that it stays easy to read: one house per line, a few of everything else."""
import json, os
PATH=os.path.join(os.path.dirname(os.path.abspath(__file__)),'creekside.json')
def load(): return json.load(open(PATH))
def save(J):
    j=lambda v: json.dumps(v,separators=(',',':')); out=[]
    for k,v in J.items():
        if not isinstance(v,list) or len(j(v))<160: out.append(j(k)+':'+j(v)); continue
        n=1 if isinstance(v[0],dict) else 6; rows=[','.join(j(q) for q in v[i:i+n]) for i in range(0,len(v),n)]; out.append(j(k)+':[\n'+',\n'.join(rows)+']')
    open(PATH,'w').write('{'+',\n'.join(out)+'}\n')
