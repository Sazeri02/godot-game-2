# Game design, version 1

Working title: **Clear Round** (placeholder, easy to change).
A realistic show jumping game for the browser. You ride one horse round one grand prix arena, go clear, and beat the clock in the jump-off.

All numbers are **starting values**. Keep them in one tuning resource so they can be changed without touching logic.
Units: metres, seconds, m/s.

## 1. What makes it feel solid

1. **The stride is the skill.** You do not react to a prompt. You shape the canter so the last footfall lands in the right place, then ask for the jump.
2. **The horse has weight.** It takes turns in arcs, changes stride gradually and never slides or snaps.
3. **You can hear the rhythm.** Hoofbeats are in time with the animation and are the main timing cue.
4. **It looks like a broadcast.** Golden afternoon light, a dressed arena, and a TV-camera replay of every round.

## 2. Loop (first milestone)

Title → course walk (orbiting overview, numbered fences, track line, time allowed) → bell → 45 s to cross the start → round → result and leaderboard → jump-off if clear → final placing → replay or ride again.

- The leaderboard holds 11 computer rivals with generated faults and times, about 4 of them clear.
- One round should take under a minute. Restart is instant.

## 3. Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Steer | A / D or ← / → | Left stick |
| Lengthen stride (hold) | W or ↑ | RT |
| Shorten stride (hold) | S or ↓ | LT |
| Gait up / down | E / Q | RB / LB |
| Jump | Space | A |
| Camera | C | Y |
| Course map | Tab | Back |
| Restart round | R | Start menu |

## 4. Gaits

| Gait | Speed | Stride length | Min turn radius | Use |
|---|---|---|---|---|
| Halt | 0 | – | – | Before the start |
| Walk | 1.7 | 1.8 | 3 | Entry |
| Trot | 3.7 | 2.6 | 5 | Entry, circling in |
| Canter, collected | 5.0 | 3.2 | 7 | Tight turns, adding a stride |
| Canter, working | 6.25 | 3.6 | 9 | Default (375 m/min) |
| Canter, forward | 7.5 | 4.0 | 13 | Jump-off, leaving a stride out |

- Canter is continuous between collected and forward. Holding W or S changes stride length by at most 0.3 m per stride. Releasing returns to 3.6 over about two strides.
- Stride rate is speed ÷ stride length (about 1.6 to 1.9 per second). Animation and audio follow it exactly.
- The horse changes canter lead by itself on a change of direction.

## 5. Jumping

### Takeoff
- Each stride has one takeoff footfall. On approach, the game knows where each coming one will land.
- **Jump** means "take off at the next footfall". Pressed one stride early, the horse leaves long.
- Ideal takeoff, measured from the forefeet to the front of the fence, is `height × k`: vertical or wall **1.2**, oxer **1.1**, triple bar **0.9**.
- With no press, the horse jumps from the last footfall at least 0.6 m short of the fence, and clearance drops by 0.15.

### Result
`e` is the distance in metres between the actual and ideal takeoff.

```
clearance = 0.20
          - 0.30 * max(0, e - 0.3)                 # takeoff
          - 0.01 * max(0, approach_angle_deg - 10) # crooked
          - 0.05 if off_centre > 1.0               # near a wing
          - 0.05 if vertical and speed > 7.0       # flat jump
          - 0.10 if spread > 1.4 and speed < 4.5   # no power
```

- `clearance >= 0.05`: clean. `0 to 0.05`: pole rattles in the cup and stays. `< 0`: the top pole falls.
- There is no dice roll. The same ride always gives the same result.
- **Refusal** if any of: `e > 1.4`, approach angle over 35°, or speed under 3.5 at a fence of 1.2 m or more.
- **Run-out** if the horse passes the line of the fence outside its wings.
- **Fall**: not in version 1. A very bad jump knocks the fence down or is refused.
- Flight follows a parabola peaking over the middle of the fence. Landing distance is about equal to the ideal takeoff. Steering is locked in the air and for one stride after.

### Assists
| Level | Shown |
|---|---|
| Schooling | Coming footfalls on the sand and the takeoff zone |
| Amateur (default) | Takeoff zone only, plus a subtle beat marker |
| Grand Prix | Nothing |

## 6. Rules and scoring

Based on FEI Jumping Rules, Table A ([rulebook](https://inside.fei.org/sites/default/files/FEI%20Jumping%20Rules%202027%20Clean_0.pdf), Art. 217 to 263).

| Event | Result |
|---|---|
| Fence knocked down | 4 penalties |
| First refusal or run-out (counted over the whole round) | 4 penalties |
| Refusal that also knocks the fence | 4 penalties, clock stops to rebuild, 6 s added |
| Second disobedience | Eliminated |
| Over time allowed | 1 penalty per second started |
| Over time limit (2 × time allowed) | Eliminated |
| Circling on course | Disobedience (allowed when re-presenting after a refusal) |
| Wrong fence or wrong direction, not corrected | Eliminated |
| Not across the start within 45 s of the bell | The clock starts anyway |
| More than 45 s to reach the next fence or the finish | Eliminated |

- A combination has one number. Faults at each element add up. After a refusal inside it, jump every element again.
- Time allowed = `ceil(track length / 6.25)`.
- Ride between the flags, red on the right and white on the left.
- **Jump-off:** clear riders only. Shortened course, against the clock. Fewest penalties wins, then fastest time.

## 7. First course

Arena **80 × 60 m** sand (x from -40 to 40, z from -30 to 30), grandstand on the south side (+z).
Positions are the centre of the front (takeoff side) rail. Direction is the way the horse travels: E = +x, N = -z.

| # | Type | Height / spread | x, z | Direction |
|---|---|---|---|---|
| Start | | | -24, 20 | E |
| 1 | Vertical (rails) | 1.35 | -14, 20 | E |
| 2 | Oxer | 1.40 / 1.40 | 7.6, 20 | E |
| 3 | Vertical (planks) | 1.45 | 28, -2 | N |
| 4A | Oxer | 1.45 / 1.40 | 6, -18 | W |
| 4B | Vertical (rails) | 1.50 | -2.6, -18 | W |
| 5 | Wall | 1.45 | -28, 1 | S |
| 6 | Oxer | 1.50 / 1.50 | -4, 6 | NE |
| 7 | Vertical (rails) | 1.55 | 12.3, -10.3 | NE |
| Finish | | | 19.4, -17.4 | NE |

- 1 to 2 and 6 to 7 are five-stride related distances (21.6 m, plus the oxer's spread at 6). 4A to 4B is one stride (7.2 m clear between them).
- Track: after 2, turn left to head north to 3 (12 m radius); left again onto the north side for 4; after 4B, left to head south to 5; left to head east, then ease north-east to 6.
- Rough track length is 220 m, so time allowed is about 35 s. Compute it from the real track path.
- **Jump-off:** 1, 2, 4A-B, 5, 6, 7 (fence 3 removed).

Distance rule for new courses: `front rail to front rail = 3.6 × (strides + 1) + spread of the first fence`.

## 8. Camera

- **Ride (default):** 5.5 m behind, 3.0 m up, 60° FOV, eased follow, looks slightly toward the next fence. It must keep the fence and the ground before it visible on approach.
- **Jump:** slight pull-out and dip, no cut.
- **Replay:** three fixed long-lens TV cameras with automatic cuts, plus one low fence-side shot. Slow motion on the last fence or a knockdown.

## 9. HUD

Top: time against time allowed, penalties, next fence number. Bottom: stride length gauge and beat marker. Messages are short ("Clear", "4 faults", "Refusal"). Nothing covers the approach.

## 10. Needed from other roles

**Art and sound**
- Horse: idle, walk, trot, canter, refusal stop; jump split into takeoff, flight and landing so it can stretch to any arc. Footfall timing marked on each gait.
- Rider: seated per gait, two-point over the fence, visible rein contact.
- Poles that fall as physics bodies; wings, cups, wall, planks, flags, start and finish markers.
- Arena: sand with hoof prints, fence dressing and flowers, grandstand with crowd, sponsor boards with **made-up brands**, trees, evening sky.
- Sound: hoofbeats per beat on sand, breathing and snorts, pole rattle and fall, bell, crowd murmur, gasp and applause.
- Every downloaded asset needs its licence and credit recorded.

**Levels and gameplay, shared data per fence:** number, element letter, type, height, spread, front rail position, direction. Levels place fences; gameplay reads them.

**Tech (targets to confirm):** 60 fps at 1080p on a mid-range laptop; download under 100 MB. The browser uses Godot's Compatibility renderer: no volumetric fog, TAA, depth of field or screen-space reflections ([Godot renderer comparison](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)). Engine is Godot 4.8, so decals (hoof prints) work on the web.

**Lighting:** do not rely on baked lightmaps, which the tech lead cannot bake on our machines. Use real-time sun shadows and sky ambient light, with shadows or ambient occlusion baked into textures in Blender where needed.

## 11. Not in version 1

Cross country, several horses or riders, career and money, multiplayer, rider's-eye camera, weather, touch controls, water jump, falls, voiced announcer.

**Next milestone, cross country:** solid fences on a rolling course, gallop, horse stamina and an optimum time. It gets its own design when the arena is good.
