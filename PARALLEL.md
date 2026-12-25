# Working on this in parallel

Work moves in one direction: `feature/<name>` to `development` to `main` to a release.

| Branch | Who it is for | How work gets in |
| --- | --- | --- |
| `feature/<name>` | One piece of work | Start it from the newest `development` |
| `development` | Developers pull from here | Pull request from a feature, merged when its GitHub runs have passed |
| `main` | Testers | Pull request from `development` when a version is ready to try, merged when its GitHub runs have passed |
| tag `v0.7.0` on `main` | Players | A release. The tag must match the version in the game |

Work gets into `development` and `main` through a pull request only, merged with a merge commit. GitHub's rules on both branches ask for the check `test` and refuse direct pushes, forced pushes and deleting.
Before merging a feature, merge `development` into it, run `tools/test.sh`, push it and wait for GitHub. Merge only when every run on that very commit is green: "Tests", and "Gradle build" where it started. A run that failed, was cancelled or is still going means wait, and passing on your own computer does not replace it.
The same goes for `main`, also for an urgent fix: only a commit whose runs are green gets in.
Raise the version name and code (`project.godot`, `export_presets.cfg`) on `development` before each merge to `main`. Google Play never accepts a version code twice.
An urgent fix starts from `main` as `feature/<name>`, and goes into both `main` and `development`.
Never commit keys or passwords.

GitHub runs `tools/test.sh` on every push to `development` and the feature branches, and tests and builds every push to `main`. Run the tests yourself before pushing all the same. The repository is public: anything pushed can be read and copied by anyone.

There are two Android builds. `tools/build_gradle.sh` is the one to give to testers and Google Play, because only it has the add-ons: saving replay videos and the earnings reminder (`addons/matatu_phone`). `tools/build_android.sh` makes the same game without them. For a new add-on: put an add-on in `addons/`, and GitHub's "Gradle build" run makes the app, compares it with the other build and starts it on an emulator. That comparison fails when an add-on brings a new permission, so change it on purpose in `tools/compare_builds.sh`, as was done for notices. Pushing a branch called `feature/try-<version>` also keeps a tester APK and AAB with the run for a day, to be signed with the upload key by whoever has it.

Shop and ads (0.9.0): the rules are in `scripts/shop/`, Google's side is `addons/matatu_shop/`, and `scripts/tester/pretend_store.gd` stands in for it in tester versions once the testers' code has been typed, with the same calls and signals. A build without Gradle has no shop and no ads. Keep to these: what is sold changes looks and sounds only, no game money and nothing by chance is for sale, and no ad comes while driving. New things for a pack go in `PACKS` in `scripts/career/workshop.gd`, at price 0 and without effects; `shop_test` checks this. The ads are Google's test ads until the AdMob account exists, and `shop_test` fails for any others.

Who owns what:

- Streets, route, light, builds, merging: `scripts/street_set.gd`, `world_builder.gd`, `route.gd`, `mats.gd`, `kit.gd`, `shaders/`, `assets/street/`, `tools/`, `export_presets.cfg`, `project.godot` version numbers.
- Career and ownership: new scripts under `scripts/career/`, saving, menus. Keep edits in `main.gd`, `hud.gd` and `trip.gd` small, and commit them apart from new files.
- People, traffic and hidden cars: `scripts/vehicles.gd`, `traffic.gd`, `assets/models/`, `art_source/` vehicle and people scripts. Keep the function names and return values in `vehicles.gd` as they are, because the streets call them. Keep models near today's triangle counts (car 10k, person 4k) or lower: the picture already draws 300-450k triangles.

Lists that only grow at the end: colours and parts in `scripts/career/workshop.gd`, and `ORDER` in `livery_code.gd`. A livery code that players share counts places in these lists, so anything put in the middle, moved or removed breaks every code made before.

Hidden cars: the model side supplies the look (`Vehicles`), the career side supplies stats, prices and saving. Agree on one id string per car.

New feature, new scene: add a line to `scripts/tester/scenes.gd`, so testers can go straight to it. What a line may say is at the top of that file, and `tools/test.sh tester` opens them all.

New text: write it in English, and add its Swahili in `scripts/words/`. `tools/test.sh words` lists what is missing, and fails when it is more than a few.
Driving: how others answer an indicator is in `scripts/signals/giving_way.gd`, and driving on the lines in `scripts/law/lane_keeping.gd`. A new thing to stop at beside the road must excuse the player for leaving the lane: see `_excused()` in `main.gd`. A new vehicle model needs a line in `scripts/signals/lamps.gd`.

Handing over: push your feature branch and tell whoever merges. Pictures and new models are easier to judge when you say which test or script shows them.
