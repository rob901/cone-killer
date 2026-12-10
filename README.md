# Cone Killer

A portrait-mode autocross driving game for Android, made with Godot 4. Hold a
finger down to accelerate, drag to steer, and race a random cone course
against the clock: every cone you hit adds 2 seconds, and passing a cone on
the wrong side or leaving the lot is a DNF.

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
| `tools/` | Icon generator |

`project.godot` and `export_presets.cfg` stay in the root, where Godot expects
them.

## Running

Open the folder in Godot 4.7 (Mobile renderer). Tests run headless, for
example:

```
godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
```

See `docs/Cone Killer Build Plan.md` for the full list of tests and the
Android build steps.
