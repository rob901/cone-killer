# Cone Killer: Build Plan

Started Dec 10, 2026 · Last updated Dec 10, 2026

## Overview

Cone Killer is a 3D autocross driving game for Android phones, built in the Godot engine. The player drives a small car through a timed course laid out with traffic cones on a large open surface. The goal is the fastest time; every cone hit adds a 2-second penalty.

The game is built in small, testable phases. Each phase ends with a check on the real test phone before the next one starts.

The project began as an idea based on the slingshot-and-upgrades loop of Tiny Ride. On Dec 10 it changed direction to timed autocross: no slingshot, a defined start and finish, and cones as the only obstacles.

## How it plays (current build)

- **Start.** Tap GO; a 2..1 countdown runs, then the timer starts.
- **Launch.** The throttle press you're holding at GO sets the launch, until you lift: down before "1" appears is a burnout launch (75% acceleration); down within 0.2 s after "1" appears is a perfect launch (125%); later than that is a bogged launch (normal for now). Pressing after GO is a normal launch. Top speed is the same in every case. A small text cue ("Burnout launch", "Perfect launch", "Bogged launch") shows at GO.
- **Drive.** With a finger down on the lower part of the screen the car accelerates by itself; drag left or right to steer. Steering is the brake: under 15% of full turn the car keeps full speed (a dead zone for small corrections); past that it slows, gently up to 3 m/s² at 60% of full turn, then more steeply up to 10 m/s² at full lock, toward a speed that drops evenly from top speed to 40% of it at full lock (so it never stalls mid-corner). Lifting the finger coasts: the steering centres, the car rolls straight and loses 1 m/s², with no braking and no acceleration. (Changed Dec 13: before, holding was the throttle and lifting slowed the car at half the acceleration rate, so you couldn't steer and slow at once.)
- **Cones.** A course is built from three kinds of marker. A single standing cone (the turning point) has a row of pointer cones lying down, tips aimed at the open side to drive through; passing it on the other side is a DNF. A gate is two standing cones 5.6 m apart, each with a pointer outside it aimed into the gap; the car must pass between them, and going outside either cone is a DNF ("Outside a gate"). A slalom is cones in a straight line: only the first has pointers (showing which side to enter on), and going the wrong side of any slalom cone is off course. A sweeper wall is a curve of 3–9 standing cones with no pointers on the outside of a sweeper, 3.5 m outside the driving line (more cones = a longer corner); crossing it is off course. Every cone is light and gets knocked away when hit (+2 s); the car keeps going. The body and all four tyres count as contact.
- **Penalties.** Each cone hit adds 2 seconds, once per cone per run. A red +2s flashes on screen.
- **Finish.** Crossing the finish line stops the timer and the car. A results panel shows time, hits and total, with a Restart button. Reset (right edge) restarts at any time.
- **Did Not Finish (DNF).** The run stops immediately if the car leaves the paved lot (its centre crosses a white edge line), passes a standing cone on the wrong side (the side away from where its pointers aim), or reaches the finish having skipped a standing cone (standing cones must be passed in order). The results panel says "Offcourse" (plus "Wrong side of a cone" or "Missed a cone" when that was the cause), the time when the run stopped, "Hits N (DNF)" and "Total DNF".
- **Course.** Random: a new course is generated each time the app launches, shown as "Course #N" (the seed; the same number always gives the same course). Restart replays it; "New course" on the results panel generates another. Each course is a zigzag across a wide open paved lot (130 m wide, length sized to the course) with white edge lines, on placeholder green ground. Legs stay within 30° of straight ahead, so no corner turns more than about 60° and the next section stays near the middle of the screen; the route always moves forward, so it never crosses itself. Corners (25 m radius) are marked by three or more standing cones on the inside with pointers aimed outward; every leg between corners is filled with a slalom so there is always a cone coming up; the finish straight is short. Spacing comes from the car: the driving line never turns tighter than the car can at top speed using 85% of full lock (`design_speed_fraction`, `steer_margin` on Course; reads the Car's `max_speed` and `max_lateral_accel`). With the current car that is a 68 m radius, so slalom cones are at least 47 m apart and a leg needs ~33 m to swing out to its first cone; `validate()` rejects any course with a tighter turn. Route lengths (total, legs, straights, and how far forward each zigzag runs) scale with top speed (`length_scale` = top speed / 22 m/s), so a faster car gets longer legs and gentler corners and the long elements still fit. Courses run about 830–1390 m, roughly 33–47 s. Cones are `cone_scale` 2.6 (was 1.4, then 1.8 and 2.2 on Dec 13) with pointers 2.7 m apart, so which way they lie is easier to see; the slalom line passes 2.75 m from each cone (`slalom_line_offset` 3.25), gates are 5.6 m and the pinch gate 5 m (all widened ~25% on Dec 13 for the bigger car), and turn cones sit 3.75 m inside the line.
- **Screen.** Portrait only. Timer, hit count and speed at the top; Reset on the right edge; the lower part of the screen is the steering and throttle zone.

## Engine: Godot 4

Godot 4 (currently 4.7.2) was chosen over Unity. It is free and small, and it stores scenes and scripts as plain text, so Claude can write and edit nearly everything directly.

|  | Godot 4 | Unity |
| --- | --- | --- |
| Cost | Free, open source, no fees | Free tier; paid plans above revenue limits |
| Install size | Roughly 100 MB editor | Several GB with Android modules |
| Language | GDScript (Python-like), or C# | C# |
| Project files | Plain text (.tscn, .gd) | Mostly binary or editor-managed |
| Working with Claude | Very easy: Claude can write whole scenes | Harder: more setup happens by clicking in the editor |
| Built-in 3D physics | Yes, with a VehicleBody3D node for cars | Yes, with WheelCollider for cars |

## Game systems

| System | Status | Notes |
| --- | --- | --- |
| Physics | Built | VehicleBody3D car (100 kg, 1.3 m wide x 2.3 m long body, wheelbase 1.56 m — scaled up 1.3x on Dec 13 to match the bigger cones, top speed 38 m/s ≈ 85 mph (22 until Dec 13, then 27.5, 31.3, 33.5), engine force 680 per rear wheel (~12.7 m/s² measured; was 600), shown in mph on the HUD), raycast wheels plus a collider per tyre; cones are 1.5 kg rigid bodies |
| Vehicle controller | Built | Finger down to accelerate automatically, drag to steer, steering slows the car (`turn_slowdown()`: `turn_free` 0.15, `turn_knee` 0.6 at `knee_decel` 3 m/s², `full_lock_decel` 10 m/s², `full_lock_speed` 0.4; the car measures what tyre scrub and drag already take and sets the engine force so the total slowdown is exactly that), lift to coast at `coast_decel` 1 m/s². Steering: (full lock at a drag of half the screen width wherever the touch starts, on a tapered curve that eases off for wide drags — `lock_drag` 0.5, `center_sensitivity` 1.15, `edge_lock` 1.0), Full lock is limited to the tightest turn the tyres can hold at the current speed (`max_lateral_accel` 25 m/s², `min_turn_radius` 4 m), so steering never asks for more than the grip; at top speed full lock is a ~58 m radius. Launch multiplier for the held press at GO. Brakes and boost to come |
| Camera | Built | Smoothed chase camera from behind and above; physics interpolation for smooth motion on the 120 Hz screen |
| Course generator | Built | `course_generator.gd` makes a route and per-leg element choices from a seed; `course.gd` builds cones, gates (passed in order) and a driving line from it, then checks the result with `validate()` and tries the next seed if anything is wrong. Each leg gets up to three random element picks, no type twice on a leg, laid out while they fit (shrinking to fewer cones if needed): offset slalom (cones staggered 2.5–4.4 m either side), lane change (2–4 single cones with a bigger sideways jump), Chicago box (entry gate, a cone on the box's near side to duck out round, exit gate), kink (one gate off to one side), chicane (a quick jog: wide round one cone, back round another just off centre), corridor (3–5 gates in a line) and pinch gate (one 5 m gate). Slaloms (Dec 13 rework): 30% of legs (`slalom_leg_chance`) are slalom straights, nearly straight ahead and sized for 3–5 cones. Slalom cones sit in a line down the middle of the leg and the driving line is a sine wave peaking `slalom_swing` 2.25 m beside each; each cone is spaced for the speed the car will have there so that the peak needs `slalom_steer` 11% of full lock (inside the steering dead zone, so the car holds top speed; first tried at 25%, which was too tight to drive). Swinging in to the first cone and out after the last uses the same gentle curve. At top speed that is a steady ~2.9 s per cone (~110 m at 85 mph), the same rhythm for the driver's finger; after a slower corner the cones start closer (the course works out the corner's best exit speed with `corner_speed()`, e.g. 64 mph out of a tight turn, ~82 m spacing) and spread out as the car accelerates (`plan_accel` 12 m/s²). Other legs are topped up with single turning cones with pointers, spaced for `fill_steer` 35% of full lock and swinging as wide as fits (3.25 m down to 1 m), carrying on a slalom if one is going (at most `max_slalom_cones` 5 in a row); leftover room stretches the gaps up to 20%, and anything beyond that becomes an open run at the start of the leg; random spacing is at most +8% so nothing reads as empty road. (Dec 13: funnel removed; lane change and chicane use single cones instead of gates; centred "filler" gates on straights removed.) Corners: a tight turn (the base radius, three or more cones inside the line with pointers), or a sweeper, decreasing-radius or increasing-radius sweeper (bigger radius): one apex cone with pointers on the inside (on the tighter half for the two-radius ones) and an outside wall of 3–9 standing cones without pointers (`sweeper_wall_offset` 3.5 m, `sweeper_wall_spacing` 14 m); crossing the wall is off course. A bigger corner that doesn't fit falls back to a tight turn. Gentle bends under 15° get one gate, and a gate marks where two legs meet nearly straight on. All spacing comes from the same steering math, so everything stays drivable flat out. After a tight turn, 40% of legs (`launch_chance`) open with an empty acceleration run of up to 2 s (`launch_run_time`). Measured over 300 courses at top speed (walls count as markers): median gap 0.42 s, 90% under 1.21 s, 99% under 1.54 s; gaps over 1.2 s are wide swings that need the room (an offset slalom or chicane at 85 mph needs 1.5–1.8 s), and generator_test fails on any "dead" gap (over 1.2 s and 25% more than its swing needs). The mix is random per seed; hairpins are left out for now |
| Run state | Built | Ready → countdown → running → finished or DNF → restart (`race.gd`). DNF on leaving the lot, passing a cone on the wrong side, or finishing with one skipped |
| UI and HUD | First style pass | Timer, hit count, +2s flash, speed, best, GO, a gear button (top right) opening a menu with Reset and New course, results panel (finish or Offcourse) with a pizza-slice (🍕) button that opens the tips popup. Styled with a project-wide theme (`ui_theme.tres`: bold condensed system font, dark translucent buttons, soft text shadows), a dark fade behind the timing area, dark panels with an orange top edge, and an orange GO pill. Real menus come later in Phase 6 |
| Best times and save data | Built | Best total per course number (seed) saved on the phone (`save_data.gd`); shown on the HUD and results panel |
| Environment and art | Base look | Sky shader (`sky.gdshader`) with fair-weather clouds from one baked noise texture (static, so sky lighting is computed once), light haze, filmic tone mapping, warm sun with soft shadows. Weathered asphalt shader (`asphalt.gdshader`: patches, aggregate grain, tar-sealed cracks) and mown-grass shader (`grass.gdshader`); painted edge lines; glossy cones with black bases and a reflective band. The car is a small two-seat roadster in the spirit of an MX-5 (no badges), built in code by `car_model.gd`: a lofted body shell with flared arches, long bonnet and open cockpit, plus raked windscreen, seats, roll hoops, flush headlamps, tail lights, mirrors, twin exhausts and alloy rims. Looks only; the collision shapes and handling are unchanged. All procedural, no texture files: the noise is baked once at load into small seamless textures (`NoiseTexture2D`), so the shaders only read textures. Performance: capped at 60 fps, 3D drawn at 75% resolution (HUD stays sharp), two shadow cascades. Still to come: cone models, surroundings |
| Audio and effects | Not started | Phase 6 |

## Roadmap

Each phase ends with a check (the gate) on the test phone. From Phase 2 on, every gate includes a steady 60 fps.

| Phase | Scope | Gate | Status |
| --- | --- | --- | --- |
| 1. Foundation | Godot set up on the laptop; a spinning cube on the phone | One-click deploy works | ✅ Done Dec 10 |
| 2. Driving | Car on a flat floor; touch steering, chase camera | Driving feels fun, at 60 fps | ✅ Mostly done Dec 10; tuning to revisit |
| 3. Timed course | Go, countdown, start and finish, timer, +2 s per hit, results, restart | One full timed run works, at 60 fps | ✅ Done Dec 10 |
| 4. First course | Autocross layout with cones on a paved strip; knockable cones; tyre contact; DNF rules | 60 fps through the full course, even after 10+ minutes of play | ✅ Done Dec 10; 10-minute heat test still to do on the phone |
| **5. Best times and save data** | Best time per course saved on the phone; best shown on the HUD; "NEW BEST!" on the results panel | Best time survives closing and reopening the app, at 60 fps | **Built; check on the phone** |
| **6. Environment and polish** | Real models (cones, car), course surroundings, sound, effects, menus and results screen | Ready to show people, at 60 fps with real art and effects | **Started Dec 10: base look (lighting, sky and clouds, surfaces, materials, HUD style). Benchmark on the phone: steady 60 fps, GPU 7.6 ms median / 9.7 ms slowest 5% of the 16.7 ms budget with the roadster model, CPU ~1.3 ms** |

Real art waits until the game is fun with grey boxes.

### Phase 4: heat test (deferred)

Phase 4 moved on before its heat test. Play about 10 laps back to back (around 10 minutes) on the test phone. It passes if the FPS counter stays at 60 or above and the phone doesn't heat up enough to slow down. The game is capped at 60 fps (`application/run/max_fps`), since the phone's 120 Hz screen otherwise doubles the work and heat.

The original Phase 4 scope (an oversized room with ramps) came from the earlier Tiny Ride idea and is dropped; ramps don't belong in autocross.

### Phase 5: best times and save data

Built Dec 10:

- The best total time (time plus penalties) per course is saved on the phone in a small file in the app's private storage (`save_data.gd`, Godot's ConfigFile). Only finished runs count; a DNF never sets a best.
- The HUD shows "Best" under the speed once a best exists. The results panel shows "NEW BEST! (was …)" in gold when a run beats it, or the current best otherwise.

To pass the gate on the phone: finish a run, close the app fully, reopen it, and check the best time is still shown.

Not done yet: saving settings (there are none yet), and targets per course such as gold, silver and bronze times (see open questions).

The earlier progression idea (distance score, coins, upgrades) came from the slingshot game and is dropped unless it comes back as a design choice.

### Phase 6: environment and polish

- **Environment.** Turn the placeholder ground beside the paved strip into a real-looking autocross site: a textured concrete or tarmac surface, vegetation and other textures beyond the edge lines, sky, distant trees or buildings, start and finish banners, flags.
- **Models.** A proper car model and proper cone models. Free low-poly packs: [Kenney](https://kenney.nl/assets), [Quaternius](https://quaternius.com), [Poly Pizza](https://poly.pizza). Use .glb (glTF) files and check each pack's license; most of these are CC0.
- **Audio.** Engine sound that rises with speed, tyre squeal in hard turns, cone hits, countdown beeps, a finish sound, menu clicks, music. Free sources: Kenney audio packs, [freesound.org](https://freesound.org).
- **Effects.** Tyre smoke or skid marks, a small puff when a cone is hit, a slight camera shake on hits.
- **Menus.** A title screen, course select, settings, and a proper results screen.

### Ideas for later (not scheduled)

- Brakes and boost (a second finger, or a button on the side of the screen).
- Stepped launch timing: each 0.1 s early or late of the perfect window steps the boost down 5% (25% → 20% → …) until it's a normal launch.
- Burnout visuals for the launch: rear wheels spinning, tyre smoke (Phase 6).
- Element types: first batch built Dec 13 (offset slalom, lane change, Chicago box, kink, sweeper, decreasing-radius sweeper, two-cone gates); second batch the same day (chicane, corridor, funnel, pinch gate, increasing-radius sweeper). Still open: hairpins (need a camera rethink, since corners are capped at 60°), a density or difficulty setting, and a faster, more flowing feel overall (the user finds it a bit too side-to-side and slow).
- Entering a course number to replay or share a specific course.
- Camera tuning: higher and tilted further down to show more of the course ahead.
- A ghost car replaying your best run (the course already produces a driving line).
- More cars with different handling.
- Further tuning of speed, steering and the course layout after playing the wide-lot course (first wave done Dec 10: top speed 15 → 22 m/s, full-lock drag 25% → 40% of screen width, road-style course replaced by a zigzag across an open lot; then corners softened from ~100° to ≤60° so the next section stays in view, corner radius 18 → 25 m, slalom spacing 18 → 24 m; then dead space tightened: every leg filled with slalom cones and the finish straight shortened, so the gap between standing cones is now median 16 m and 99% under 32 m, down from 99% under 118 m; then steering softened for wide drags: full lock moved from 40% of screen width to the screen edge with a tapered curve, then a bug fixed where full lock came sooner when the touch started off-centre, and the curve softened slightly; then full lock at speed limited by grip, since the old angle limit asked for up to ~70 m/s² sideways and made the car slide — full-lock radius at 15 m/s went from 4.4 m to 11 m, then tightened 20% to 9 m; then course spacing tied to the car's steering so every element is drivable flat out with 15% lock to spare).

## Android-specific concerns

- **Frame rate.** Target a steady 60 fps on a mid-range phone. Keep polygon counts low, use few real-time lights, and use Godot's Mobile renderer.
- **Heat and battery.** 3D games warm phones up fast. Watch for slowdowns after 10 or more minutes of play.
- **Screen shapes.** Phones range from 16:9 to 20:9 and taller, with notches and rounded corners. Keep UI inside safe areas. The game is locked to portrait.
- **Touch input.** One finger steers and throttles; the touch zone must not overlap HUD buttons. Big hit targets; no reliance on hover.
- **Install size.** Compress textures (ETC2/ASTC) and audio (OGG) to keep the APK small.
- **Later, for release.** A release keystore, an Android App Bundle (.aab) for the Play Store, a privacy policy, and any ads or in-app purchase SDKs.

## Working on the project

- **Repo:** [github.com/rob901/cone-killer](https://github.com/rob901/cone-killer) (public). Nothing personal is committed: no device identifiers, keystores, passwords or local paths. `.gitignore` covers signing files, export credentials, builds and device logs.
- **Layout:** `project.godot` and `export_presets.cfg` stay in the root (Godot needs them there). `scenes/` (main.tscn, car.tscn), `scripts/` (game code), `shaders/` (asphalt, grass, sky), `ui/` (theme, gear icon), `icons/` (app icon layers), `docs/` (this plan), `tests/` (headless tests, previews, autopilot), `tools/` (icon generator).
- **Tools on the laptop:** Godot 4.7.2, OpenJDK 17 (Homebrew), the Android SDK from Android Studio. Use the Android SDK's `adb` (`~/Library/Android/sdk/platform-tools`).
- **Live tuning:** use Remote Deploy in the Godot editor; changes made in the editor show up on the phone while the game runs. Save (Cmd+S) to keep them.
- **Headless tests:**
  - `godot --headless --fixed-fps 60 --script res://tests/drive_test.gd` checks the course layout (no crossings, cone clearance, everything on the lot, gates passable in order), acceleration and coasting, the three DNF rules, restart, the sharpest corner and widest leg angle, and a full autopilot run on course #1 (clean run 38.9 s, 0 hits).
  - `godot --headless --fixed-fps 60 --script res://tests/tire_hit_test.gd` checks that a cone clipped only by a tyre counts as a hit.
  - Frame-rate benchmark on the phone without touching it: `adb shell run-as com.conekiller.game touch files/bench`, launch the app, and it drives one run on autopilot and logs `BENCH:` stats (`adb logcat -s godot`): frame rate plus GPU/CPU time per frame, which shows the headroom left under the 60 fps cap. Force-stop the app first; the flag is only checked at startup. Benchmark runs save to a separate file, never the player's best times.
  - App icon: `python3 tools/make_icon.py` redraws the icon (a standing cone with a pointer cone lying in front of it, on dark asphalt) as Android adaptive icon layers in `icons/` (`icon_foreground.png`, `icon_background.png`, `icon_monochrome.png`, set in the export preset) plus `icons/icon.png` (project icon), and the HUD gear (`ui/gear.png`).
  - `godot --resolution 800x600 --script res://tests/car_preview.gd -- /tmp/car` renders the car from four angles.
  - `godot --fixed-fps 60 --resolution 720x1544 --script res://tests/preview.gd -- /tmp/shot` (needs a window, not headless) saves screenshots of the ready screen, driving and the results panel, for checking the look on the laptop.
  - `godot --headless --fixed-fps 60 --script res://tests/generator_test.gd` builds 300 random courses and checks every one (valid layout, sharpest corner, same seed gives the same course), then drives 12 with the autopilot (all must finish with 0 hits). It also prints the gaps between standing cones along the driving line.
  - `godot --headless --fixed-fps 60 --script res://tests/turn_slowdown_test.gd` holds each steering amount from top speed and checks the slowdown rate and the speed it settles at against `turn_slowdown()`, then checks coasting (1 m/s², steering centred).
  - `godot --headless --fixed-fps 60 --script res://tests/launch_test.gd` checks launch timing: burnout 0.75×, perfect 1.25×, bogged and after-GO normal, and lifting ends the effect.
  - `godot --headless --script res://tests/save_test.gd` checks best-time saving and reloading. Tests use their own save file and never touch real best times.
- **Build for the phone:** `mkdir -p build`, then `godot --headless --export-debug "Android" build/cone-killer.apk`, then install it with `adb install -r`.

## Open questions

- [ ] Should hitting a pointer cone (lying down) cost +2 s like a standing cone? Currently yes, as in real autocross.
- [ ] Should driving off the paving feel different (less grip on grass) once there is real ground, or is the DNF enough?
- [ ] Targets per course (gold, silver and bronze times), or only personal bests?
- [ ] Art style for Phase 6: low-poly, realistic, or something else?
- [ ] Personal project, or eventually on the Play Store? If the store: free with ads, paid, or in-app purchases?
- [x] Portrait or landscape? **Portrait only.**
- [x] Controls: **hold to accelerate, drag to steer, lift to coast.** Brakes and boost later.
- [x] Controls revisited (Dec 13): **finger down = automatic acceleration, steering angle sets the slowdown, lift = coast straight.** Next: tune the feel, and the course spacing (it was designed for flat out with up to ~84% lock, which now slows the car).
- [x] Setting: **autocross course with cones on a paved strip.**
- [x] Leaving the course: **DNF** if the car leaves the paving or goes the wrong side of a standing cone.
- [x] Laptop: **macOS (Apple Silicon).**

## Sources

- [Godot downloads](https://godotengine.org/download)
- [Godot VehicleBody3D docs](https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html)
