"""Kills per minute alive, per class, from pages written by t_balance.gd: bal.py <name prefix> ... ; counts straight from the raw pages, separately from the game's own math"""
import json,glob,sys,math
def load(ps): return [json.load(open(f)) for p in ps for f in sorted(glob.glob('/tmp/bal/%s_*.json'%p))]
def table(ps):
    P=load(ps); n=4; k=[0]*n; d=[0]*n; t=[0]*n; sp=[0]*n; sk=[0]*n; us=[0]*n; hd=[0]*n; g=[0]*n; dist=[0]*n; W=[0]*n; M=[[0]*n for _ in range(n)]
    for q in P:
        for w,c,s,tk,e,wh in q['lives']: t[c]+=tk/3600; sp[c]+=wh
        for w,c,u in q['specials']: us[c]+=u
        for r in q['deaths']:
            d[r[4]]+=1
            if r[1]>=0:
                k[r[2]]+=1; M[r[2]][r[4]]+=1; late=r[6]&16; spec=not late and (r[5] in (3,4,7) or r[6]&12)
                if spec: sk[r[2]]+=1
                if not (r[6]&24) and r[5] in (0,1,2,7): g[r[2]]+=1; hd[r[2]]+=r[6]&1; dist[r[2]]+=math.dist(r[7:10],r[10:13])/10
    r=[k[i]/max(t[i],.01) for i in range(n)]
    print('%-22s %2d matches %5.0f min  '%(','.join(ps)[:22],len(P),sum(q['seconds'] for q in P)/60)+'  '.join('%s %.2f +-%.2f'%(['Jim','Bob','Tucker','James'][i],r[i],r[i]/max(k[i],1)**.5) for i in range(n))+'   best/worst %.2f  without James %.2f'%(max(r)/min(r),max(r[:3])/min(r[:3])))
    if '-v' in sys.argv:
        print('   K/D      ','  '.join('%.2f'%(k[i]/max(d[i],1)) for i in range(n)),'  spawns',sp,'  life s',['%.0f'%(t[i]*60/max(d[i],1)) for i in range(n)]); print('   special  uses',us,' kills',sk,' per use',['%.2f'%(sk[i]/max(us[i],1)) for i in range(n)],' every s',['%.0f'%(t[i]*60/max(us[i],1)) for i in range(n)])
        print('   heads    ',['%.0f%%'%(100*hd[i]/max(g[i],1)) for i in range(n)],' distance',['%.1f'%(dist[i]/max(g[i],1)) for i in range(n)]); print('   row beats column', [['%2.0f%%'%(100*M[a][b]/max(M[a][b]+M[b][a],1)) for b in range(n)] for a in range(n)])
if __name__=='__main__':
    for a in [x for x in sys.argv[1:] if x!='-v']: table(a.split('+'))
