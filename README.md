# godot-game-2

Equestrian show jumping in **Godot 4.8 stable**, Compatibility renderer, exported to the web.

## Folders

| Folder | Holds | Owner |
|---|---|---|
| `boot/`, `project.godot`, `export_presets.cfg`, `.github/` | engine settings, start-up, export, CI | tech lead |
| `docs/` | design | designer |
| `gameplay/` | riding and jumping | gameplay |
| `levels/`, `ui/` | arenas, menus, HUD | level and UI |
| `assets/` | models, textures, sound, credits | art and sound |

## Conventions

- The game starts at the first of `ui/main_menu.tscn`, `levels/grand_prix.tscn` that exists (see `boot/boot.gd`).
- Input actions: `steer_left`, `steer_right`, `pace_up`, `pace_down`, `jump`, `gait_up`, `gait_down`, `camera`, `course_map`, `look_left`, `look_right`, `restart_round`, `pause`.
- 3D physics layers: 1 world, 2 horse, 3 poles. Jolt, 60 ticks, physics interpolation on.
- Tests: put a `tests/run_tests.gd` (`extends SceneTree`, quit non-zero on failure) in your folder.
- Assets: the repo is public. Commit only assets whose licence allows redistribution, record licence and credit in `assets/`, keep textures at 2K or less and files under 25 MB. Never commit API tokens.

## Run

    ./run_tests.sh
    mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
    python3 -m http.server -d build/web 8000
