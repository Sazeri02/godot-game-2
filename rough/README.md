# Rough games

Three one-minute games, each built on a different idea, made to find out which one this game should be.
They are drafts: the play is there, the finish is not. The live game does not load anything from this folder.

| | Address | You |
|---|---|---|
| Loose | `/rough/?loose` | are the horse, loose in the town square on market day, and everyone wants your rope |
| Joust | `/rough/?joust` | hold a heavy lance and ride at the village, one person at a time |
| Tide | `/rough/?tide` | bring thirty-two ponies in off the sandbanks before the sea does |

`/rough/` alone lets you pick. On a desktop: `godot --path . res://rough/rough.tscn -- --tide`.

- `rough_horse.gd`, `rough_sound.gd` and `rough_screen.gd` are shared: a horse that goes where it is pointed, sounds from the game's own recordings, and the words and thumbs.
- They are exported by the "Rough" preset, whose main scene is `run/main_scene.rough` in `project.godot`.
- `tools/bake_herd.gd` bakes the ponies in `tide/` from the game's horse. `loose/piano.ogg` was made for this.
- Phones get the full-size textures here; the live game's phone build does not cover this folder.

Once one is picked, the other two and this folder go.
