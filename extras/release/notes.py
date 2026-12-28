import json,sys
last=json.load(open('whats_new.json'))[-1]
if last['version']!=sys.argv[1]: sys.exit('whats_new.json has nothing about '+sys.argv[1])
print('**%s**\n\n%s\n'%(last['title'],'\n'.join('- '+n for n in last['news'])))
if int((sys.argv[1]+'.0.0').split('.')[2])>=90:
    print('**This is a beta: an unfinished version for testing.** To get it, open Settings > Updates in the game (0.9.2 or newer) and press "Download beta". The same page brings back the normal version.')
else:
    print('If you already have 0.5.5 or newer, just start the game: it updates itself. Otherwise pick your file below: the one ending in `-Windows.zip` or `-Linux.zip`. The `update-` files are only for the game itself.')
