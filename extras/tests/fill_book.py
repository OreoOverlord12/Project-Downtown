"""Puts balance test pages into the sandbox's logbook so the Stats page has something to show: fill_book.py <prefix> [more prefixes]"""
import json,glob,sys,os,time
D='/root/.local/share/godot/app_userdata/Class Shooter/logbook'; os.makedirs(D,exist_ok=True); [os.remove(f) for f in glob.glob(D+'/*')]
fs=[f for p in sys.argv[1:] for f in sorted(glob.glob('/tmp/bal/%s_*.json'%p))]
for i,f in enumerate(fs):
    q=json.load(open(f)); q['when']=int(time.time())-3600*7*i-1800
    if i>=len(fs)*2//3: q['game']='0.4.9'
    json.dump(q,open('%s/%s_%s.json'%(D,time.strftime('%Y-%m-%d_%H-%M-%S',time.localtime(q['when'])),q['match']),'w'),separators=(',',':'))
print(len(fs),'pages')
