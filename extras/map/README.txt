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
   creekstuff.py      what stands in and around the creek: footbridges, boards, boulders, landings
   fine.py            what makes a house look lived in, inside and out, its yard and the street. It works from the
                      floor plan, so it fits every house. FINE and FINE_AREA in creekside.py say where it's used so far
   creekside.py       puts it all together
   broken.py          what can break and what burns: hit boxes, pieces, and the light without all of it. creekside.py
                      runs it at the end

   1. python3 creekside.py plan      a picture from above, /tmp/creekside.png, and how far people can see
   2. python3 creekside.py final     builds it and traces the light, twice. "draft" and "beta" are faster
   3. extras/tests/import_map.sh --name=creekside --title=Creekside --view=-34,24,58,4,0,-6
   4. extras/tests/import_shapes.gd -- --map=res://maps/creekside.tscn     finer hit boxes for bullets
      Then where health packs can be: python3 creekside.py rooms, and extras/tests/find_rooms.gd, see its top
   5. the picture in the game when you pick where to start: extras/tests/plan_shot.gd, then plan.py, see its top

   Something moved, and only the hit boxes matter for now: "python3 creekside.py rules", then step 3 with
   --only=rules. That takes half a minute. What you see stays as it was until the next full run, and so do the finer
   hit boxes for bullets (step 4 needs the pictures and the hit boxes of the same run).

   To make a thing breakable: "with s.thing('chair'):" around what draws it. The name has to be in KINDS in
   scripts/shared/breakable.gd. "car:sedan" and the like are vehicles, see KINDS in map_vehicles.gd.
   Names of chunks matter: "_in" is hidden far away together with the rooms, "_near" even sooner (map_look.gd),
   "creek_" keeps its exact shape at any distance, "red" and "blue" change their color with the viewer.
   A new sign or picture: textures.py, next to the others with a fixed place, then import_map.gd with --signs.

   screens.py finds places for hedges, walls and trucks that cut the longest views, see its top.
   Pictures: extras/tests/map_shots.gd. Things breaking and burning: break_shots.gd and vehicle_shots.gd.
   Crossing the creek: t_cross.gd (is there a way without jumping), t_exposed.gd (from how many places can
   somebody be seen on the way), t_bridge.gd (footbridges that fall), t_swim.gd.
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
