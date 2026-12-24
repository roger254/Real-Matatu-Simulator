# Matatu (realistic look, 0.2.0)

Godot 4.8 project, GL Compatibility renderer. Sounds are made in code. Vehicle models, building fronts and liveries are our own, made by the scripts in `art_source/` (Blender as the `bpy` Python package).
Road, soil, grass, concrete, tree and sky pictures come from Poly Haven, and the body shapes of the people from MakeHuman. Both are CC0: free for commercial use, no credit required.

- `scripts/route.gd` road shape, stages, bumps, speed check
- `scripts/world_builder.gd`, `vehicles.gd` scenery, vehicles, people; `mats.gd` all materials; `kit.gd` builds textured geometry
- `assets/` textures and models the game loads. `people.glb` must go through `art_source/people_colours.py` after `humans.py`
- `scripts/player.gd` driving feel; `traffic.gd` other vehicles
- `scripts/trip.gd` passengers, fares, tips, comfort, target (tune the money here)
- `scripts/hud.gd` buttons and screens; `main.gd` ties it together

Tests:
- `godot --headless --fixed-fps 60 -s tests/touch_test.gd` checks the on-screen buttons
- `godot --headless --fixed-fps 60 -- --autodrive --trips=2 [--style=rude]` drives whole trips by itself

Build: `KEYSTORE=... tools/build.sh`
