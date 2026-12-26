import json,sys,glob,collections
C=['Jim','Bob','Tucker','James','Carl']; G=[['Medium AR','Heavy AR'],['Shotgun','Double','Auto SG'],['Uzi','Light SMG','Heavy SMG'],['Heavy sn','Light sn','DMR'],['Launcher']]
K='GUN PISTOL HEAD CAR DASH FALL SWITCH HELLFIRE GRENADE LAUNCHER FIRE CLAYMORE BAT'.split()
def table(names):
    t=collections.Counter()
    for n in names:
        for f in glob.glob('/tmp/bal70/%s_tally.json'%n):
            for k,v in json.load(open(f)).items(): t[k]+=v
    time=collections.Counter(); kills=collections.Counter(); why=collections.defaultdict(collections.Counter); second=collections.defaultdict(collections.Counter)
    for k,v in t.items():
        q=k.split('/')
        if q[0]=='time': time[(int(q[1]),int(q[2]))]+=v/3600
        if q[0]=='kill':
            c,m,s,cause,how=map(int,q[1:]); kills[(c,m)]+=v; name='DECOY' if how&8 else ('LATE' if how&16 else (K[cause] if s==9 or cause not in(1,2) else (['pistol','revolver','bat'] if c!=4 else ['old SMG','pistol','revolver','bat'])[s])); why[c][name]+=v
    r=[]
    print(','.join(names),' minutes',round(sum(time.values())/12,1),'per side')
    for c in range(5):
        T=sum(v for (a,b),v in time.items() if a==c); N=sum(v for (a,b),v in kills.items() if a==c); D=t['death/%d'%c]; r.append(N/max(T,.01))
        print('%-7s %.2f/min  K/D %.2f  '%(C[c],r[-1],N/max(D,1)),'  '.join('%s %.2f (%d)'%(G[c][m],kills[(c,m)]/max(time[(c,m)],.01),kills[(c,m)]) for m in range(len(G[c]))),'   ',', '.join('%s %d%%'%(a,round(100*b/max(N,1))) for a,b in why[c].most_common()))
    print('best/worst %.2f, without James %.2f'%(max(r)/min(r),max(r[:3]+r[4:])/min(r[:3]+r[4:])),' thrown', {k:int(v) for k,v in t.items() if k.startswith('thrown') or k in('mine','fire')})
for a in sys.argv[1:]: table(a.split('+'))
