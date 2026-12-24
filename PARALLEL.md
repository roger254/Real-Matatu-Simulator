# Working on this in parallel

Start from the branch `realistic` in `/mnt/project-files/matatu-game/matatu-history.bundle`:
`git clone -b realistic /mnt/project-files/matatu-game/matatu-history.bundle matatu && cd matatu && git checkout -b <your-branch>`

Who owns what:

- Streets, route, light, builds, merging: `scripts/street_set.gd`, `world_builder.gd`, `route.gd`, `mats.gd`, `kit.gd`, `shaders/`, `assets/street/`, `tools/`, `export_presets.cfg`, `project.godot` version numbers.
- Career and ownership: new scripts under `scripts/career/`, saving, menus. Keep edits in `main.gd`, `hud.gd` and `trip.gd` small, and commit them apart from new files.
- People, traffic and hidden cars: `scripts/vehicles.gd`, `traffic.gd`, `assets/models/`, `art_source/` vehicle and people scripts. Keep the function names and return values in `vehicles.gd` as they are, because the streets call them. Keep models near today's triangle counts (car 10k, person 4k) or lower: the picture already draws 300-450k triangles.

Hidden cars: the model side supplies the look (`Vehicles`), the career side supplies stats, prices and saving. Agree on one id string per car.

Handing over: commit on your branch, then write only your branch to a bundle in your own folder:
`git bundle create /mnt/project-files/matatu-game/branches/<your-branch>.bundle realistic..<your-branch>`
Then message the thread "Design matatu driving career game". Do not overwrite `matatu-history.bundle`; that thread merges and refreshes it.

Before handing over, run `godot --headless --path . -s tests/touch_test.gd` and one full trip:
`godot --headless --fixed-fps 60 --path . -- --autodrive --trips=1`
