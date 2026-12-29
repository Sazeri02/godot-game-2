# Three more horses

**Dolly and Stan can be ridden, as a test, since 2026-12-29:** as catch rides, one class each on the jump-off course. The rest of this page, Mouse included, is still only design, and the numbers below are older than the riding with weight.

## Catch rides

Somebody is a rider short. Their horse stands at the rail, they say what they think you should know, and you get a minute and two practice fences before the class. You can go again on the same horse as often as you like.

- What a horse is like: `gameplay/horse/horse_ways.gd`. Who asks and what they say: `ui/catch_ride.gd`.
- The owner may be wrong and stays wrong afterwards. Shannon's mum is right about Dolly. Jean is wrong about Stan. The game never says which.
- **Dolly** goes left on the way to a fence under 1.20, and further the longer she is let. A little right rein from the start holds her. More than half a rein for 0.3 s in the last 11 m and she swings right.
- **Stan** wakes for 5 s after one leg. Another within 2.4 s, or one held for 0.45 s, and he shuts off for nearly 3 s.
- No Bond, no trust, and no easier riding on them. Best times are kept for each horse, and nothing on them moves Bramble's class or run.
- Check after any change to the riding or the course: `levels/tools/ride_strange.gd`. A rider who knows the horse has to do clearly better than one who rides it like Bramble.

How Bramble works is in `partnership.md`. The three below use the same machinery: trust saved per horse, one thing that changes within a round, signs you can read on the horse about three seconds ahead, no meter, no dice.

Each one asks for a different thing from the rider's hands.

| Horse | What goes wrong | What you do | Built on (ids stay) |
|---|---|---|---|
| Bramble | Looks at things, gets hot | Keep your leg on, straight | `bramble` |
| Dolly | Goes left | Steer for it, early and not much | `comet` |
| Stan | Goes to sleep | Ask once, then leave him | `juniper` |
| Mouse | Won't be changed late | Decide early, then sit still | `atlas` |

The names replace Comet, Juniper and Atlas wherever a player sees them.

## Words a player reads

- What someone at the yard would say, leaning on the door. Short.
- Say what happened. No moral, no encouragement, no summing up.
- Some things are only reported ("Shied at the tub."). Nobody explains them.
- Each horse has a **door note**: a card on the stable door, in handwriting. Notes can be wrong.

## Dolly

Eight, mare, raced twice and was no good at it. Bold.

> **Dolly.** Goes left. Vet's looked, back lady's looked. Don't try pulling her mane.

- **Habits, never explained:** stops to stare at nothing in the gateway. One buck after a fence she enjoyed.
- **Goes wrong:** from about 15 m out her left shoulder bulges and her nose tips right. She takes off and lands left of where you aimed, which spoils the next line.
- **You do:** a little right rein, early, aiming right of centre. Chase it with more than half the steering in the last three strides and she swings the other way.
- **The odd part:** over a big one (1.25 and up) she is nearly dead straight.
- **Starting numbers:** drift 0.05 rad/s on approach, up to 1.6 times that when tired, a third of it at 1.25 and up. Lands up to 0.6 m left. Turn `line_assist` off for her.
- **Trust:** shrinks the drift, never below half. On a left turn she falls in, which a rider who knows her can use.
- **First meeting:** one wide fence off a straight line, three times. Her hoof prints in the turf show where she went.

| Course | Name | Heights | What is on it |
|---|---|---|---|
| 1 | Tuesday, after work | 0.90 to 1.00 | 6 wide fences with long approaches, first left turn |
| 2 | Club night, floodlit | 1.05 to 1.15 | Two related lines and a double, where landing left costs a stride |
| 3 | The open | 1.15 to 1.30 | A 2.2 m wide stile off a right turn, then a big last oxer she jumps straight |

Result lines: "Landed left. You'd allowed for it." "You chased her and she went the other way." "Dead straight over the big one. Typical."

## Stan

Fourteen, gelding, been round a riding school and sold twice.

> **Stan.** Needs plenty of leg.

The note is wrong, and the game never says so. Plenty of leg is what puts him to sleep.

- **Habits, never explained:** a big sigh before going in. There is a flower tub by the ring that he has passed hundreds of times. He shies at it.
- **Goes wrong:** between fences he switches off. Ears go sideways, the stride goes flat and the hoofbeats get heavy. He drops a hind leg on small fences.
- **You do:** one squeeze, three to six strides out (strip up and back, or tap W), then leave him. Holding it on makes him worse.
- **The odd part:** at 1.30 and up he wakes by himself and is lovely.
- **Starting numbers:** a squeeze lasts 5 s, 8 s at full trust. Held over 1.5 s it wears off three times as fast. Asleep: 0.8 m/s slower and 0.08 m less clearance. Awake: 0.05 m more. A squeeze is pace rising past +0.4 and coming back within 1.2 s.
- **Trust:** a squeeze lasts longer, and in a muddle he will find a leg for you.
- **First meeting:** two small fences far apart. Kicking all the way gets the second one down.

| Course | Name | Heights | What is on it |
|---|---|---|---|
| 1 | Sunday, nobody about | 0.90 to 1.00 | 6 fences, long gaps to nod off in |
| 2 | Unaffiliated, class 3 | 1.05 to 1.15 | A five-stride line where you will want to keep kicking, and the tub |
| 3 | The big class | 1.25 to 1.35 | Big fences he sails, then a little upright last that he will have down if you both relax |

Result lines: "One squeeze. He heard it." "You nagged. He stopped listening about fence three." "Shied at the tub." "Flew the big one and kicked out the baby."

## Mouse

Seventeen, gelding, very large. Evented for years with somebody else. Cross country is his.

> **Mouse.** Knows his job. Don't fiddle.

- **Habits, never explained:** turns one circle, always to the right, before he will stand. Looks back over his shoulder once at the start, then goes.
- **Goes wrong:** change the stride inside the last three strides and up goes his head. Do it again and he takes over if he likes you, or stops if he doesn't yet.
- **You do:** get him right from further out, then sit still. The jump aid is optional with him: left alone he jumps without the usual penalty, but he will not rescue a bad plan made early.
- **The odd part:** careful and bold outside, a bit careless in the ring, as if it bores him.
- **Starting numbers:** the quiet zone is the last 3 strides (about 11.5 m on his stride). A change is pace moving more than 0.3. In the ring, clearance is 0.04 m less.
- **Trust:** from 0.7 he allows one late correction.
- **First meeting:** a line of two, set so the fix has to be made before the first.

| Course | Name | Heights | What is on it |
|---|---|---|---|
| 1 | In the ring | 1.15 to 1.20 | 7 show jumps, related lines |
| 2 | The back field | 0.90 to 1.00 | Schooling, no clock: 10 solid fences (log, brush, roll top, ditch), one just over a crest |
| 3 | The long way round | 1.00 to 1.10 | About 900 m, 14 jumping efforts, optimum time about 1 min 45 s, one water if it can be made to look right |

Result lines: "Left him to it. He liked that." "Changed your mind two out. So did he." "Had his look back. Off you went."

## Cross country (Mouse only, to begin with)

- Gallop on between fences. He comes back to you on his own well before a fence.
- Solid fences. Nothing falls down. A hard hit is a stumble. There are no falls in this version.
- Scoring as in eventing: 20 penalties for a stop or run-out, 40 for a second at the same fence, out on the third. 0.4 penalties for each second over the optimum time. Out at twice the optimum time. ([British Eventing penalties](https://britisheventing.com/compete/rules-and-safety/penalties)) Check the exact wording in the rulebook before it is built.

## Needed when built

- **Gameplay:** drift with a visible shoulder (new pose field), the squeeze, the quiet zone, gallop and stumble, cross country judging. Per-horse tuning stays in `horse_roster.gd`. Stan's and Dolly's habits must not reach the career or practice modes.
- **Art:** buck, sigh, circle before standing, the look back, hoof prints that stay, the flower tub, solid fences, a field with gentle rises, handwriting on the door notes. No new horse model: the four coats carry them. A slightly bigger scale for Mouse if it holds up.
- **Levels:** nine courses. Each gets one line on the course walk in the same voice.
- **Test:** each horse needs test riders showing that its own answer works and that the other horses' answers do not.

## Bramble's words, suggested swaps

| Now | Instead |
|---|---|
| "Careful, clever and easily worried. / Brave for a rider she believes in. / She remembers how you treated her." | A door note: "Bramble. Looks at everything. Don't haul on her. Likes a pat." |
| "She got you out of trouble. That is what trust is for." | "She got you out of that one." |
| "She looked hard at the wall, and went on her own courage." | "Had a good look at the wall. Went anyway." |
| "Will she trust me?" / "Can I keep her calm?" / "Do we have each other?" | Drop the questions. Name the courses like classes: "Schooling", "Evening class", "Under lights" |
