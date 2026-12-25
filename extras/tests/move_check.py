import re,sys
# scores and kills must never go down in the match that everybody ends up in
rows=[]
for l in open(sys.argv[1],errors='replace'):
    m=re.match(r'\[P(\w) ([\d.]+)\] (.*)',l)
    if not m: continue
    s=re.search(r'gen (\d+) host (\S+) \| (\d+):(\d+) left (-?\d+)s no (\d+) \| (.*?) \+ (\d+) bots',l)
    if s: rows.append((float(m[2]),m[1],int(s[1]),s[2],int(s[3]),int(s[4]),int(s[5]),int(s[6]),{x.split('#')[0]:tuple(map(int,x.split()[-1].split('/'))) for x in s[7].split(', ') if '#' in x},m[3][:26]))
t0=float(rows[0][0]) if rows else 0
rows=[((r[0]-t0+500)%1000,)+r[1:] for r in rows] # the clock starts over at 1000
rows.sort(key=lambda r:r[0])
best={}; top=(0,0); bad=0; last=None; gens=set(); alone=[]
for t,w,g,h,a,b,left,no,ppl,what in rows:
    gens.add((g,h))
    if len(ppl)<=1 and a+b<sum(top)-2: alone.append((t,w)); continue
    if a+b<sum(top)-1 and bad<int(sys.argv[2] if len(sys.argv)>2 else 12): print("score went down: %.2f (shown time, minus %.0f) %s gen %d %d:%d, before %s (%s)"%(t,500-t0,w,g,a,b,top,what)); bad+=1
    if a+b>sum(top): top=(a,b)
    for n,(k,d) in ppl.items():
        k0,d0=best.get(n,(0,0))
        if k<k0-1 or d<d0-1: print("%.2f %s: %s had %d/%d, now %d/%d (gen %d, %s)"%(t,w,n,k0,d0,k,d,g,what)); bad+=1; best[n]=(k,d)
        else: best[n]=(max(k,k0),max(d,d0))
print("final score %s, hosts %s, %d reports, alone for a while: %d, problems: %d"%(top,sorted(gens),len(rows),len(alone),bad))
