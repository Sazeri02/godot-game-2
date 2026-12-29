# The partnership

One horse, **Bramble**: careful, clever, easily worried, and very brave for a rider she believes in.
The code is `gameplay/horse/bond.gd`; every number is a constant or a line there.
Everything she does has a cause in the ground, the fence or the riding. There is no dice roll anywhere,
no meter on screen during a round, and with 20 m of clear approach about three seconds between the first sign and the consequence.

## Three things she carries

| | How long | What it is |
|---|---|---|
| **Trust** 0..1 | saved between rounds | what she thinks of you. Starts at 0.35 |
| **Tension** 0..1 | this round only | how wound up she is |
| **Known things** | saved between rounds | what she has already met and been fine with |

## Her temperament
1. **She looks.** Something new (water, a wall, a bright filler, a flapping banner) gets her attention
   from about 25 m, even when it stands behind another fence: ears and head go to it, she shortens by herself and drifts away from it.
   *Answer:* keep her straight with your leg on. Then she goes. Pulling or wandering makes it worse, and she stops.
   Once she has jumped it well, that kind of thing bothers her less for good, but she will always look.
2. **She rushes when wound up.** Floodlights and a crowd, a knocked leg, a hard gallop, a wrenched turn or a long pull raise tension.
   She then runs at fences on a longer, flatter stride. *Answer:* short holds, not one long pull; a big quiet
   turn; or just leave her alone in a steady canter. She blows out when it leaves her.

## A hand on her neck
Stroke her while she stands: rub a thumb along her neck, or press the jump button, which is a pat whenever there
is nothing to jump. About three pats settle her, more if she came in wound up. If she had stopped at something she
takes it in meanwhile, and it is smaller the next time. The view comes round to her head while she stands.

On a phone the stride strip pushed up is the leg, and a quick flick down is a short hold.

## The first meeting
`Bond.meet(id, buzz)` instead of `ride_with`. She does not know her rider, so she stops at the first thing with 0.6
spook or more, whoever rides. She has to be stroked before she listens. Then a leg takes her over at the second try,
and at the third she goes whatever the rider does. A rider who never strokes her gets over at the fourth. An older partnership in the save file is left alone.
Put her back with `respawn(transform)` after the horse's `settled(thing)` signal, 28 m from the fence. `stroked(calm)` counts from 0 to 1.
`RoundState.forgiving` stops the judge from marking any of it.

## What moves trust
- **Up:** a fence met well; something scary ridden straight and forward; a pat (jump button in the two
  seconds after landing, with no fence close ahead); a quiet finish; standing with her until she has had a look.
- **Down:** asking from a hopeless spot, a rail hit hard, a pull in the last stride, a crooked or crawling
  approach. Never down for something she chose herself.

## What trust does
- **She saves you.** A trusting horse finds the extra push or the short step when you got it wrong. The game
  knows when she did (the jump would have failed without it). A save costs a little trust, so it cannot be farmed.
- **She keeps going.** Low trust and a doubtful approach end in a stop. High trust jumps the same approach.
- **She waits for you.** Low trust makes her sort out fewer strides by herself and get wound up faster.

## What the model gets: fields on HorsePose (all smoothed, all 0 when no partnership is ridden)
| Field | Range | Show it as |
|---|---|---|
| `ears` | -1 pinned back .. 0 soft .. 1 pricked | ears |
| `attention` | radians left of straight ahead | head and eye turn to the thing, one ear with it |
| `doubt` | 0..1 | neck up, back tight, tail still, weight behind |
| `tension` | 0..1 | tail swishing, jaw, sweat, quick breath |
| `effort` | 0..1 | breathing: flanks and nostrils, slow to come down |
| `stroke` | 0..1 | a hand moving along her neck while she stands: she lowers it and softens |

Signals on the horse: `noticed(what: Node3D, strength)`, `saved(fence)`, `patted()`, `eased()` (she blows out,
a good place for the snort). `BodyMotion` bends neck and trunk; ears,
eyes, breathing, sweat, tail and the pat belong to the model.

## Building courses for it
- On a fence: `spook_kind: StringName` (`water`, `wall`, `filler`, `shade`, ...) and `spook: float` 0..1.
  0.3 is a glance, 0.6 needs riding, 0.9 needs trust or a perfect approach. Fences without them are plain.
- Beside the track: any Node3D in group `spooks` with the same two properties and `spook_radius` in metres
  (banner, umbrella, photographer, the gate). She drifts away from it as she passes.
- She sees things from 25 m if they are ahead of her, so give 20 m or more of clear approach to a first meeting.
- Three courses that each ask one question: **1. Will she trust me?** (one new thing, shown gently, then again)
  **2. Can I keep her calm?** (a gallop that ends in a short, careful distance) **3. Do we have each other?**
  (the things from 1 and 2 together, and a last fence where a good partnership gets you home).
- Start a partnership round with `Bond.ride_with(HorseRoster.BRAMBLE, buzz)` before the horse is spawned (buzz is how
  wound up the place makes her: 0 for a quiet ring, 0.3 under floodlights), and
  `Bond.ride_alone()` for every other mode, which then rides exactly as today.
- After a round: `Bond.current.story` is a list of `{fence, change, words}` for the result card, in plain sentences.

## Is it fair?
Ridden by five kinds of test rider, nine to twelve rounds each on the three courses, starting from the same trust:
the good one ends at 0.9 and clear, the clumsy one near 0.8 with a few saves, the one who gallops but calms her
at 0.6 and fastest, the one who gallops and never calms her at 0.1 with stops, the rough one at 0.1.
