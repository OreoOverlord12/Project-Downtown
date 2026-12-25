import json,sys
last=json.load(open('whats_new.json'))[-1]
if last['version']!=sys.argv[1]: sys.exit('whats_new.json has nothing about '+sys.argv[1])
print('**%s**\n\n%s\n'%(last['title'],'\n'.join('- '+n for n in last['news'])))
print('If you already have 0.5.5 or newer, just start the game: it updates itself. Otherwise pick your file below: the one ending in `-Windows.zip` or `-Linux.zip`. The `update-` files are only for the game itself.')
