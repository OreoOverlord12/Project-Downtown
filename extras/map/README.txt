THE TOOLS THAT MADE THE MAPS
============================

They only write files into maps/, models/ and textures/. The game itself never needs them. The Python ones
run in /home/claude/art. setup.sh makes that folder.


CREEKSIDE
---------
   creekside.json     where everything stands: roads, houses, fences, trees, hedges, the shallow spots of the creek.
                      layout.py reads and writes it
   homes.py           the houses: a plan with rooms, doors, stairs and furniture is enough, the rest follows
   land.py            the ground: roads with bends, sidewalks, lawns, the creek, bridges
   creekside.py       puts it all together

   1. python3 creekside.py plan      a picture from above, /tmp/creekside.png, and how far people can see
   2. python3 creekside.py final     builds it and traces the light. "draft" is a lot faster and good enough for a look
   3. extras/tests/import_map.sh --name=creekside --title=Creekside --view=-34,24,58,4,0,-6

   screens.py finds places for hedges, walls and trucks that cut the longest views, see its top.
   Pictures: extras/tests/map_shots.gd. Swimming, and how bots cross the creek: extras/tests/t_swim.gd.
   A match with bots only, as fast as the PC can: extras/tests/t_mapbots.gd, then map_report.py for pictures and numbers.


THE CITY
--------
After changing the buildings (city.py), everything below has to run again, in this order:
   1. city.py, then extras/tests/import_map.sh      the meshes, the light and the hit boxes
   2. breakables.py ... extras/tests/import_bare.gd   what can break, see the top of breakables.py
   3. extras/tests/import_shapes.gd                 hit boxes for bullets on signs, lamps and chairs
   4. extras/tests/import_links.gd                  the chain-link fences, and where bots can walk
   5. lights.py, whose.py, extras/tests/import_whose.gd   whose shadow it is, and the lamps that go
                                                    out. See the top of whose.py

Without new buildings:
   - Another chain-link fence: change the list in import_links.gd and run it.
   - A thing takes shots in the wrong place: import_shapes.gd, then import_links.gd.

Then these have to say 0 failed: extras/tests/t_075.gd, t_080.gd, t_ways.gd, t_leftover.gd.

Guns, sights and everything else that's held (things.py, arsenal.py, sights.py): after a change, run the script, then
extras/tests/import_things.gd with the names of what changed.

Hands and how they hold things:
   1. extras/tests/dump_hands.gd     the hands out of the models, into /home/claude/art/out
   2. hands_from_game.py             closes them into surfaces that can be measured
   3. grip/sdf.c                     build it once, see the top of the file
   4. grips.py [names]               where every wrist goes and how far every finger bends
   5. knuckles.py                    the brass knuckles, made to measure from the fists. After grips.py.
   viewhold.py shows a hold from all sides, without starting the game.
