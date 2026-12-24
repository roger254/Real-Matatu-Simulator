# Matatu (first drivable version, 0.1.0)

Godot 4.8 project, GL Compatibility renderer. All models and sounds are made in code; there are no outside assets.

- `scripts/route.gd` road shape, stages, bumps, speed check
- `scripts/world_builder.gd`, `vehicles.gd`, `mesh_kit.gd` scenery, vehicles, people
- `scripts/player.gd` driving feel; `traffic.gd` other vehicles
- `scripts/trip.gd` passengers, fares, tips, comfort, target (tune the money here)
- `scripts/hud.gd` buttons and screens; `main.gd` ties it together

Tests:
- `godot --headless --fixed-fps 60 -s tests/touch_test.gd` checks the on-screen buttons
- `godot --headless --fixed-fps 60 -- --autodrive --trips=2 [--style=rude]` drives whole trips by itself

Build: `KEYSTORE=... tools/build.sh`
