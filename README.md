# Cone Killer

A portrait-mode autocross driving game for Android, made with Godot 4. Keep a
finger down and the car accelerates by itself; drag to steer (turning slows
the car, more turn = more slowdown), and lift to coast. Race a random cone
course against the clock: every cone you hit adds 2 seconds, and passing a
cone on the wrong side, going outside a gate or leaving the lot is a DNF.

## Play it on your computer

1. Install [Godot 4.7](https://godotengine.org/download) (the standard
   version, not .NET).
2. Download this repo (Code → Download ZIP, or `git clone`).
3. Open Godot, choose **Import**, and select `project.godot` in the downloaded
   folder. The first import takes a minute.
4. Press **Run** (F5 on Windows/Linux, Cmd+B on macOS).

Controls on a computer: click **GO**, then hold the mouse button down (the car
accelerates) and drag left/right to steer (the mouse acts as a finger); let
go to coast. The arrow keys also work: hold Up as the finger, Left/Right to
steer.

## Put it on an Android phone

You need, once:

- **Godot export templates:** in Godot, Editor → Manage Export Templates →
  Download and Install (same version as the editor).
- **Java (JDK 17):** for example [Eclipse Temurin 17](https://adoptium.net/)
  or `brew install openjdk@17` on macOS.
- **Android SDK:** the easiest way is to install
  [Android Studio](https://developer.android.com/studio) and let it download
  the SDK (it includes `adb`).
- In Godot, Editor → Editor Settings → Export → Android: set **Java SDK
  Path** to the JDK 17 folder and **Android SDK Path** to the SDK folder.
  Godot creates a debug signing key for you; you don't need your own for
  testing.

On the phone:

1. Settings → About phone → tap **Build number** seven times to turn on
   Developer options.
2. Settings → Developer options → turn on **USB debugging**.
3. Plug the phone into the computer and accept the "Allow USB debugging?"
   prompt on the phone.

Then either:

- **One click:** in Godot, the phone appears as a button in the top-right
  (Remote Deploy / One-click Deploy). Click it and the game installs and opens
  on the phone. Edits you make in Godot appear while it runs.
- **Or build an APK:** Project → Export → Android → Export Project (debug),
  then install it with `adb install -r build/cone-killer.apk`. You can also
  copy the APK to the phone and open it there (allow installs from unknown
  sources when asked).

The game supports 64-bit ARM Android phones (nearly all phones from the last
several years). Once installed it stays on the phone like any other app; the
cable is only needed to install updates.

## Layout

| Folder | Contents |
| --- | --- |
| `scenes/` | `main.tscn` (the game), `car.tscn` |
| `scripts/` | Game code: car, course and course generator, race rules, HUD, camera, saves |
| `shaders/` | Asphalt, grass and sky |
| `ui/` | UI theme and HUD icons |
| `icons/` | App icon (Android adaptive icon layers) |
| `docs/` | Build plan: design, systems, roadmap and how to test |
| `tests/` | Headless tests, screenshot previews, test autopilot |
| `tools/` | Icon generator (Python with Pillow) |

`project.godot` and `export_presets.cfg` stay in the root, where Godot expects
them.

## Tests

Tests run without a window from the project folder (with `godot` on your
PATH), for example:

```
godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
godot --headless --fixed-fps 60 --script res://tests/generator_test.gd
```

See `docs/Cone Killer Build Plan.md` for the full list of tests and tools.
