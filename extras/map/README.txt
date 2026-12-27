THE TOOLS THAT MADE THE CITY
============================

They only write files into maps/, models/ and textures/. The game itself never needs them. The Python ones
run in /home/claude/art: copy this folder there first, then run textures.py and tex_extra.py once.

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
