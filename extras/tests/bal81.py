"""What the bots do with everything, out of the tallies of t_balance.gd: bal81.py /tmp/bal/a /tmp/bal/b ..."""
import json,sys,collections
C=['Jim','Bob','Tucker','James','Carl']; G=[['Em-Four','Skar'],['Remmy','Coach Gun','Double-A'],['Oozi','Skorpio','Oomph'],['Arktik','Skout','SR-52'],['Thumper']]
S=[['Klock','Magnum','Stubby']]*4+[['Grease Gun','Klock','Magnum','Stubby']]; M=['fists','knuckles','bat','sledge']; N=['grenade','claymore','concussion','ping']
K='GUN PISTOL HEAD CAR DASH FALL SWITCH HELLFIRE GRENADE LAUNCHER FIRE CLAYMORE MELEE'.split()
t=collections.Counter()
for n in sys.argv[1:]:
    for k,v in json.load(open(n+'_tally.json')).items(): t[k]+=v
mins=collections.Counter(); kills=collections.Counter(); why=collections.defaultdict(collections.Counter); total=0
hand=collections.Counter(); got=collections.Counter()
for k,v in t.items():
    q=k.split('/')
    if q[0]=='time': mins[int(q[1])]+=v/3600
    if q[0]=='hand':
        c,s,p=map(int,q[1:]); hand[[G,S,[M]*5,[N]*5][s][c][p]]+=v/3600
    if q[0]=='kill':
        c,m,s,cause,how,me=map(int,q[1:]); total+=v; kills[c]+=v
        what=M[me] if me!=9 else (S[c][s] if s!=9 else (G[c][m] if K[cause] in('GUN','HEAD','LAUNCHER') else K[cause].lower())); why[c][what]+=v
        if not how&8: got[what]+=v
print('%d kills'%total)
for c in range(5): print('%-7s %5.2f kills/min  K/D %.2f   '%(C[c],kills[c]/max(mins[c],.01),kills[c]/max(t['death/%d'%c],1)),', '.join('%s %.1f%%'%(a,100*b/max(kills[c],1)) for a,b in why[c].most_common()))
print('in the hands: minutes, kills, kills per minute')
for k,v in sorted(hand.items(),key=lambda q:-q[1]): print('  %-11s %7.1f %6d  %.2f'%(k,v,got[k],got[k]/max(v,.01)))
print('thrown',{k:int(v) for k,v in t.items() if k.startswith('thrown') or k in('mine','fire')},'dazed %.2f%% of the time'%(100*t['dazed']/3600/max(sum(mins.values()),.01)))
