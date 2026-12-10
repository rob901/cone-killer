# Tiny Ride-Style Android Game: Build Plan

Dec 10, 2026

## Overview

The plan: build a 3D physics driving game for Android in the Godot engine, starting from a car that drives on a phone and growing it in small, testable steps.

The inspiration is [Tiny Ride](https://apkcombo.com/app/com.tiny.ride.game/) (CrazyLabs). Its core loop: pull back a slingshot, launch a tiny RC car into a giant everyday world (kitchens, sidewalks, gardens), drive as far as possible while household objects act as obstacles, then spend earnings on upgrades to go farther next run.

The main difference from earlier Android app projects: instead of Kotlin in Android Studio, the game is built in a game engine. The engine supplies 3D rendering, physics, input and audio, and exports an APK that installs on the test phone the same way as before.

This doc is investigation only. Which Tiny Ride ideas to keep and what to change comes after the foundation runs on the phone.

## Choosing an engine

Recommendation: Godot 4. It is free, small, and stores scenes and scripts as plain text, so Claude can write and edit nearly everything directly.

|  | Godot 4 | Unity |
| --- | --- | --- |
| Cost | Free, open source, no fees | Free tier; paid plans above revenue limits |
| Install size | Roughly 100 MB editor | Several GB with Android modules |
| Language | GDScript (Python-like), or C# | C# |
| Project files | Plain text (.tscn, .gd) | Mostly binary or editor-managed |
| Working with Claude | Very easy: Claude can write whole scenes | Harder: more setup happens by clicking in the editor |
| Ecosystem | Smaller, growing fast | Huge: tutorials, asset store, ad SDKs |
| Built-in 3D physics | Yes, with a VehicleBody3D node for cars | Yes, with WheelCollider for cars |

Unity is worth revisiting only if a specific asset or ad network later demands it. A prototype in Godot is cheap to throw away if that happens.

## Core game systems

Nine systems make up the game. The first three decide whether driving feels good, so they get the most early attention.

| System | What it does | Notes |
| --- | --- | --- |
| Physics | Wheels, suspension, collisions, ramps, gravity, the launch impulse | Godot's VehicleBody3D handles wheels; tuning grip and weight is most of the work |
| Vehicle controller | Turns touch input into steering, throttle, brake | Drag to steer: one thumb drags left or right in the lower half of the screen. Tune dead zone, sensitivity and return-to-centre on the phone |
| Camera | Follows the car smoothly from behind and above | Lag, look-ahead and collision avoidance matter; a bad camera makes good physics feel bad |
| Slingshot launch | Drag back to aim and set power, release to fire | A spring line, a power meter, then an impulse on the car's body |
| Levels | Oversized rooms and yards built from 3D models with colliders | Start with one room. Simple box colliders run faster than exact mesh shapes |
| Game loop and state | Menu, launch, drive, run ends, results, upgrade, repeat | A small state machine; a run ends when the car stops or flips |
| Progression | Distance score, coins, upgrades (speed, launch power, grip, fuel) | Upgrade costs and effects live in one data file for easy tuning |
| Save data | Keeps coins, upgrades and best distance between sessions | Godot's ConfigFile or a JSON file in the user data folder |
| UI and HUD | Distance counter, buttons, results screen, upgrade shop | Godot's Control nodes. Distance and coins along the top; pause and settings buttons along the left or right edge; lower half kept clear for the steering thumb. All inside the safe area |

## Content: models, audio, effects

Placeholder art first, real art later: grey boxes are enough to prove the driving is fun.

- **3D models.** The car plus giant everyday objects (cups, books, shoes, toys). Free low-poly packs: [Kenney](https://kenney.nl/assets), [Quaternius](https://quaternius.com), [Poly Pizza](https://poly.pizza). Use .glb (glTF) files, which Godot imports directly. Check each pack's license; most of these are CC0.
- **Audio.** Engine hum that rises with speed, slingshot stretch and snap, bumps and crashes, coin pickups, menu clicks, background music. Free sources: Kenney audio packs, [freesound.org](https://freesound.org).
- **Effects.** Dust behind the wheels, sparks on hard hits, a speed-lines effect after launch, a small camera shake on crashes. Godot's GPUParticles3D covers these.
- **Lighting and look.** A bright, toy-like style with simple baked or ambient lighting stays fast on phones and suits the miniature theme.

## Android-specific concerns

Test on the real phone early and often. Performance problems are far cheaper to fix in week one than after levels are built.

- **Frame rate.** Target a steady 60 fps on a mid-range phone. Keep polygon counts low, use few real-time lights, and use Godot's Mobile or Compatibility renderer.
- **Heat and battery.** 3D games warm phones up fast. Watch for slowdowns after 10 or more minutes of play.
- **Screen shapes.** Phones range from 16:9 to 20:9 and taller, with notches and rounded corners. Anchor UI to safe areas. The game is locked to portrait (Project Settings > Display > Window > Handheld > Orientation = Portrait).
- **Touch input.** Drag to steer with one thumb; the drag zone must not overlap HUD buttons. Big hit targets; no reliance on hover.
- **Export setup.** Godot needs the Android SDK path, a JDK, and a debug keystore. The SDK from the existing Android Studio setup can be reused.
- **Install size.** Compress textures (ETC2/ASTC) and audio (OGG) to keep the APK small.
- **Later, for release.** A release keystore, an Android App Bundle (.aab) for the Play Store, a privacy policy, and any ads or in-app purchase SDKs.

## Roadmap

Six build phases, each ending in a check on the test phone:

| Phase | Scope | Gate |
| --- | --- | --- |
| ~~1. Foundation~~ ✅ Done Dec 10 | Godot set up on laptop; spinning cube on the phone | One-click deploy works |
| ~~2. Driving~~ ✅ Mostly done Dec 10 (revisit tuning later) | Car drives on a flat floor; touch steering, chase camera | Driving feels fun, at 60 fps |
| ~~3. Timed course~~ ✅ Done Dec 10 | Go button, 2..1 countdown, start and finish line, timer, +2 s per hit | One full timed run works, at 60 fps |
| **4. First level** (next) | One oversized room; obstacles and ramps | 60 fps in the full room, even after 10+ minutes of play |
| 5. Progression | Distance score and coins; upgrades and save data | Upgrades change runs, at 60 fps |
| 6. Polish | Real models, sound, effects; menus and results screen | Ready to show people, at 60 fps with real art and effects |

Work moves to the next phase only after its gate passes on the real phone. Phase 1 passed on Dec 10 (test phone at 120 fps, live sync from the editor working); Phase 2 mostly passed on Dec 10 (feels good; steering and speed to be retuned once there are real courses); Phase 3 passed on Dec 10 (clean run ~24 s); Phase 4 is next; real art waits until the game is fun with grey boxes.

**Design change (Dec 10):** the slingshot is out. A run is a timed course with a defined start and finish. After Go and a 2..1 countdown the player holds a finger down to accelerate and drags it to steer; lifting it slows the car at half the acceleration rate. Course objects are small boxes that get knocked away; each one hit adds a 2-second penalty (once per box per run). Side walls are solid with no penalty. Details get refined after Phase 1.

From Phase 2 on, every gate includes a steady 60 fps on the test phone. An on-screen FPS counter (Engine.get_frames_per_second()) stays in debug builds from Phase 1, so a drop shows up the moment it happens rather than at the end of a phase.

## Step 1 in detail: a 3D scene on the test phone

Goal for the first session: a coloured cube on a floor, lit and seen through a camera, running on the test phone from a Godot export.

1. Download the current stable Godot 4 "Standard" build for your laptop's OS from [godotengine.org](https://godotengine.org/download). No installer is needed; unzip and run.
2. In Godot, open Editor > Manage Export Templates and download the templates for your version.
3. Open Editor Settings > Export > Android. Set the Java SDK path (a JDK 17) and the Android SDK path (reuse the one from Android Studio).
4. Create a new project with the Mobile renderer.
5. Build a test scene: a Node3D root, a MeshInstance3D floor, a MeshInstance3D cube, a DirectionalLight3D, and a Camera3D aimed at the cube. Save it and set it as the main scene.
6. Add a short script that slowly rotates the cube, so it is obvious the game loop is running.
7. Open Project > Export, add an Android preset, and let Godot create a debug keystore if it asks.
8. Connect the test phone with USB debugging on. Use the one-click deploy button (top right of the editor) or export an APK and install it with adb.
9. Confirm the cube spins smoothly on the phone. Then commit the project to git.

Done when: the spinning cube runs on the phone, and a change made in the editor shows up on the phone after one click.

## Open questions

- [ ] Which parts of Tiny Ride to keep, and what makes this version different (new launch method, setting, goal, multiplayer)?
- [x] Portrait or landscape? **Portrait only.**
- [x] Steering: **drag to steer, hold to accelerate, lift to coast.** Brakes and boost come later.
- [ ] Art style: low-poly toy look, or something else?
- [ ] Personal project, or eventually on the Play Store? If the store, free with ads, paid, or in-app purchases?
- [x] Laptop OS: **macOS (Apple Silicon).** Android SDK already at ~/Library/Android/sdk; needs a JDK 17.

## Sources

- [Tiny Ride on APKCombo](https://apkcombo.com/app/com.tiny.ride.game/)
- [Tiny Ride on BlueStacks](https://www.bluestacks.com/apps/racing/tiny-ride-on-pc.html)
- [Godot downloads](https://godotengine.org/download)
