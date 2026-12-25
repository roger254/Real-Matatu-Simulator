# Real Matatu Simulator

Godot 4.8 project, GL Compatibility renderer. Sounds are made in code. Vehicle models, building fronts and liveries are our own, made by the scripts in `art_source/` (Blender as the `bpy` Python package).
Road, soil, grass, concrete, tree and sky pictures come from Poly Haven, and the bodies, clothes and hair of the people from MakeHuman. Both are CC0: free for commercial use, no credit required.

- `scripts/route.gd` road shape, stages, bumps, speed check
- `scripts/world_builder.gd`, `vehicles.gd` scenery, vehicles, people; `mats.gd` all materials; `kit.gd` builds textured geometry
- `assets/` textures and models the game loads. The people come from `art_source/people2.py` and `people_join.py`, then `bolder.py` gives them brighter outfits, hats, bags and livelier moves; the moves are saved with `tools/moves.gd`
- `scripts/player.gd` driving feel; `traffic.gd` other vehicles; `road_feel.gd` how those take bumps and potholes
- `assets/street/coast_a`, `sea_a` and `lake_a` are the coast town, the beach road and the lake road, shaped in `art_source/street/coast.py` through `street.py`, `bake.py` and `lm.py`. The coconut palm (`palm.glb`, `palm.png`) comes from `art_source/palm.py`
- `scripts/herds.gd` animals beside the park and in dry country; their models come from `art_source/animals.py`. The loud matatus come from `art_source/nganya.py`
- `scripts/walkers.gd` people who walk along and across the road. `Vehicles.act(person, "walk")` sets what anyone does; `shaders/people.gdshader` moves them
- `scripts/map/` the maps: `map_data.gd` lays out every road in `Route.ALL`, `mini_map.gd` is the small one while driving, `area_map.gd` the whole area
- `scripts/law/` the police stop (`police_stop.gd`), what they look at on your own matatu and what it costs to put right (`roadworthy.gd`), and close calls (`close_call.gd`). The fines are in `scripts/career/violations.gd`
- `scripts/places/` things to do along the road: `places.gd` runs them, each is a `Place` in its own file (fuel, inspection, stickers, short cuts, mending potholes, improving stages, breakdowns, helping stuck matatus, racing your best trip, driving tests). Prices are at the top of each file
- `scripts/trip.gd` passengers, fares, tips, comfort, target (tune the money here)
- `scripts/hud.gd` buttons and screens; `main.gd` ties it together
- `scripts/career/career.gd` job, money, cars, loans, garages, crews, property, driving record and saving (tune prices here)
- `scripts/career/career_ui.gd` the screen between trips; `conductor_game.gd` the fare and change game; `cabin.gd` the inside of the matatu, with seated passengers
- `scripts/game_menu.gd` the menu behind the pause button, in every kind of drive. A new page gets a line in `_draw_page`; what is lost by leaving is said in `_loss`
- `scripts/weather.gd` rain: how often, grip, puddles over `Route.POTHOLES`, and damage to the car (tune at the top). `shaders/rain.gdshader`, `splash.gdshader` and `puddle.gdshader` draw it; `street.gdshader` reads the global `wet`
- `scripts/fun/` what makes a trip worth repeating: `hustle.gd` side jobs before a trip, `streak.gd` pay for smooth driving, `goals.gd` the nearest reward on the result screen, `radio.gd` music and the time of day, `menu_music.gd` music behind the menus, `opening.gd` the first minute of a new career, `dream.gd` the pinned goal, `help.gd` driving help and colours, `trip_save.gd` stop and carry on with a trip
- `scripts/tester/` the tester menu: start anywhere in the career, set up a drive, or open a scene, in a career file of its own. `scenes.gd` lists the scenes. It is reached from Settings with a code; `keypad.gd` keeps only a salted hash of it, so never write the digits in the repository. The pretend shop starts with the code too. Public builds leave the folder out, so no other script may name its classes
- `scripts/fun/help.gd` the help options, `help_ui.gd` their page: steering, braking, how hard giving change is (easy, normal, hard), time to answer, larger text, safe colours
- `scripts/words/` English or Swahili. All code writes English, and the game shows it in the chosen language by itself. `words.gd` finds the Swahili and says at its top how to add a line; the `sw_*.gd` files hold the words. **A new text needs a line there**, and only `draw_string`, copied words and notices need `tr()`. Write whole sentences in one string, with `%s` where something changes
- `scripts/journey/` the introduction: `journey.gd` the steps of the first days and what the player knows already, `lessons.gd` everything Otis explains and when (add a line there for a new system), `coach.gd` his plate and the light round what he means. Tests play without him unless they set `Journey.in_tests`
- `scripts/look/` how everything looks: `board.gd` holds the colours, letters, boards, buttons and signs that all pages use, `lobby.gd` is the first screen of every working day (`plan()` says what its board and large button do), `loading.gd` the boot and loading screens with their tips, `warm.gd` loads a road ahead of time. The game starts in `boot.tscn`, which shows the name and then loads `main.tscn`. `tests/look_shots.gd` takes pictures of every page
- `scripts/controls/` how the player steers (arrows, wheel or tilt), where the buttons are, and the keys and controller buttons: `controls.gd` keeps the choices, `tilt.gd` reads the phone, `controls_ui.gd` is the page and `layout_editor.gd` moves the buttons. A new driving button goes in `Hud._ready` and in `Controls.PADS`
- `scripts/share/` the replay of the last 15 seconds (`replay.gd` remembers places, `replay_ui.gd` shows them and makes the video), the earnings reminder, and `phone_link.gd`, the way to our own Android add-on in `addons/matatu_phone/`. Its Java files are in `android/` there; `tools/build_addon.sh` turns them into the `.aar`
- `scripts/trip_extra.gd` the base for passenger features that live for one trip: `fill_or_go.gd`, `requests.gd`, `fare_run.gd` and `night_run.gd` in `scripts/career/`. `scripts/night.gd` draws the dark, `lost_found.gd` holds the lost property stories
- `assets/music/` radio tracks, one folder for each time of day. Its README says how to add one and which licences are allowed
- A trip's result may hold `extra`, a list of `[label, amount]` lines that `Career.finish_trip` adds to the bill
- `scripts/quality.gd` picture levels, Low to Ultra: `LOOK` says what each one draws, `STEPS` what automatic picks from. New scenery needs nothing special: anything with a `visibility_range_end` follows the level. `shaders/street_plain.gdshader` is the simple street for Low
- `WorldBuilder` keeps the shapes of the last two roads, so `_chunk()` may only add `MeshInstance3D` and signs
- `scripts/career/safe_file.gd` writes every save, and keeps the one before it
- On-time pay: `PACE`, `STOP_TIME` and `ON_TIME_PAY` in `trip.gd`. The timetable is worked out once, from the stages as they stand when the trip starts
- `scripts/story/` the player's phone and reasons to come back. `story.gd` holds the parts and is told about every trip and shift: crew jobs, family, chama, weekly challenge, welcome back, titles, monthly chapters, town radio, `boost.gd` (double XP for optional tasks; what gives how much is at its top), and `kenya_calendar.gd` with its street decorations. Add new chapters in `chapters.gd` and new years of Idd in `kenya_calendar.gd`
- `scripts/empire/` the long game. `empire.gd` holds the parts: driver skills, crew training, the newcomer, the morning board, shares of each route, convoys and moving to another city. The roads of Mombasa and Kisumu are in `route.gd`; `Route.ALL` and `Route.FIRST` always mean the city the career is in
- `scripts/career/violations.gd` traffic offences. Fines are a tenth of the published Kenyan schedule; overloading, "more than 20 over" and the points per offence are our own values

Tests: `GODOT=path tools/test.sh` runs every check below, or name some: `tools/test.sh map drive`.
- `godot --headless --fixed-fps 60 -s tests/career_test.gd` checks the career rules and old saves
- `godot --headless --fixed-fps 60 -s tests/play_test.gd -- conduct` (or `cabin`, `offences`, `own`, `rain`) plays each part in the real game
- `godot --resolution 1280x720 -s tests/shots.gd -- DIR` takes pictures of the career screens
- `godot --resolution 1280x720 -s tests/rain_shots.gd -- DIR` takes pictures of rain and times it; `--autodrive --rain` drives in it
- `godot --resolution 1280x720 -s tests/cabin_shots.gd -- DIR` takes pictures of the conductor's view
- `godot --headless --fixed-fps 60 -s tests/map_test.gd` checks both maps. With a screen and `-- DIR` it takes pictures too
- `godot --fixed-fps 60 -s tests/street_test.gd -- DIR` checks walking people and traffic on bumps and holes, with pictures
- `godot --headless --fixed-fps 60 -s tests/places_test.gd` checks the things to do along the road, with pictures like the map test
- `godot --headless --fixed-fps 60 -s tests/roadside_test.gd` checks breakdowns, helping others, the best trip and the driving tests, with pictures like the map test (add `tests`, `help`, `best` or `breakdowns` after the folder for one part)
- `godot --headless --fixed-fps 60 -s tests/police_test.gd` checks police stops, papers and condition, standing passengers and close calls; `tests/police_shots.gd -- DIR [stop|bad|scare|page|tout] [--film]` takes pictures; `--autodrive --police` is stopped on every trip
- `godot --headless --fixed-fps 60 -s tests/touch_test.gd` checks the on-screen buttons
- `godot --headless --fixed-fps 60 -s tests/controls_test.gd` checks tilt steering, moved buttons and changed keys, with pictures like the map test
- `godot --headless --fixed-fps 60 -s tests/standing_test.gd` checks reputation, levels, the plan for the day and wrong passengers
- `godot --headless --fixed-fps 60 -s tests/fun_test.gd` checks side jobs, the streak, goals and the radio; `tests/fun_shots.gd` takes their pictures
- `godot --headless --fixed-fps 60 -s tests/boost_test.gd` checks double XP: what gives it, when its clock runs, and that it never changes the pay
- `godot --headless --fixed-fps 60 -s tests/story_test.gd` checks the phone and the story on chosen dates; `tests/story_shots.gd -- DIR` takes pictures of them
- `tests/empire_test.gd` checks the long game's rules and both new cities, `tests/convoy_test.gd` drives a convoy, and `tests/empire_shots.gd -- DIR` takes pictures
- `godot --headless --fixed-fps 60 -s tests/words_test.gd` checks the Swahili and lists every text that has none yet; `tests/words_shots.gd -- DIR` takes pictures of it
- `godot --headless --fixed-fps 60 -s tests/journey_test.gd` checks the introduction; `tests/journey_shots.gd` plays the first days from the first second and takes a picture of each explanation
- `godot --headless --fixed-fps 60 -s tests/start_test.gd` checks the opening, the pinned dream, the driving help and a stopped trip; `tests/start_shots.gd` takes their pictures
- `godot --headless --fixed-fps 60 -s tests/menu_test.gd` checks the pause menu in every kind of drive, with pictures like the map test
- `godot --headless --fixed-fps 60 -s tests/steady_test.gd` damages trip files, calls at bad moments and presses anything in random scenes; `-- 400 7` presses through 400 scenes with seed 7
- `godot --headless --fixed-fps 60 -s tests/tester_test.gd` opens every career point and scene of the tester menu; `tests/tester_shots.gd -- DIR [part of a scene's name ...]` takes pictures of the scenes named
- `godot --resolution 1280x720 -s tests/standing_shots.gd -- DIR` takes pictures of those screens
- `godot --headless --fixed-fps 60 -- --autodrive --trips=2 [--style=rude]` drives whole trips by itself

Builds:
- `tools/build_android.sh` makes the Android APK, and the AAB when it gets the upload key
- `KEYSTORE=... tools/build.sh` makes the browser version and a test APK, both with the tester menu
- `TESTER=1 tools/build_android.sh` makes the files for testers. Without `TESTER` it makes the public ones, which have no tester menu

How work reaches players is in `PARALLEL.md`.
