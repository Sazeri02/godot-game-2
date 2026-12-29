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

## Phones

The game is designed for iPhone and, for now, played and tested in the browser. There is no native build until it is asked for.

- Devices with a touch screen as their main pointer load `index-phone.pck` (textures at 1024 px or less), draw 3D at about 1.2 million pixels.
- CI builds it with `.github/phone_build.sh`.
- `?fps` on the play link shows the frame rate, the quality step (0 is full) and the 3D size. `?quality=0` to `3` holds a step; otherwise a slow device steps down by itself (`boot/render_budget.gd`).
- An emulated screen shows layout and touch, not speed, memory limits or Safari itself. Those need a real iPhone.

Notes for a later native build: an iOS preset with `application/export_project_only=true`, `import_etc2_astc=true` and an app icon produces an Xcode project even on Linux; compile it on a GitHub macOS runner with `CODE_SIGNING_ALLOWED=NO` (not yet tried). The Mobile renderer draws the current lighting darker and would need its own pass.
