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

## Performance

`boot/render_budget.gd` caps the browser's 3D view at about 1080p. The browser uses 2x MSAA.

## iPhone (paused)

The browser is the current target. Findings from 2026-12-28, for when the iPhone build resumes:

- Add an iOS export preset with `application/export_project_only=true`. It needs `rendering/textures/vram_compression/import_etc2_astc=true` and an app icon (`config/icon`). The export then produces an Xcode project, even on Linux.
- Compile it on a GitHub macOS runner (`macos-26`, or `xcode-27` for the iOS 27 SDK) with `xcodebuild` and `CODE_SIGNING_ALLOWED=NO`. Not yet tried.
- The Mobile renderer draws the current lighting darker and flatter, and used about 440 MB of textures against 345 MB. It would need its own lighting pass.
