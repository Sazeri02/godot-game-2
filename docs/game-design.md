# Game design, version 2

Working title: **Clear Round** (placeholder, easy to change).
A realistic show jumping game designed for **iPhone and iPad**, held sideways. For now it is built and tested in the browser. It is built around horses with their own ways (`partnership.md`, `horses.md`). The career and daily course below are extras and are not being extended.

All numbers are **starting values**. Keep them in tuning resources so they can be changed without touching logic.
Units: metres, seconds, m/s.

## 1. What makes it feel solid

1. **The stride is the skill.** You do not react to a prompt. You shape the canter so the last footfall lands in the right place, then ask for the jump.
2. **The horse has weight.** It takes turns in arcs, changes stride gradually and never slides or snaps.
3. **You can hear the rhythm.** Hoofbeats are in time with the animation and are the main timing cue.
4. **It looks like a broadcast.** Late afternoon sun or floodlights, a dressed arena, and a TV-camera replay of every round.

## 2. Loop

**Yard** (home screen) → Career, Daily course, Riding school or Tack room → course walk → bell → round → result, rosette and progress to the next reward → jump-off if the class has one → ride again or next course.

- Three taps or fewer from launch to riding. "Ride again" is one tap.
- A round takes 30 to 75 seconds, so a session can be two minutes.
- Career classes are placed against 11 computer riders.
- Everything works offline with no account. Progress saves after every round.

## 3. Controls

### Touch (the main way to play)
Landscape only. Controls keep clear of the notch and home bar, and fade while not touched.

| Thumb | Control | Behaviour |
|---|---|---|
| Left | **Steer** | Touch anywhere in the left third and drag sideways. Analogue: distance sets how tight the turn is. Lift to ride straight. |
| Right | **Stride strip** | Drag up to lengthen, down to shorten. It **stays where you leave it** and returns to working after the next landing, so the thumb is free to jump. |
| Right | **Jump** | Large button (at least 88 pt) below the strip. Acts on touch down, never on lift. |

- A round starts in canter. There are no gait buttons: after a refusal, push the strip up to move off again.
- Vibration: light on takeoff, firm on landing, double on a knocked pole, a tick on a perfect takeoff. It can be turned off.
- Settings can swap the hands. Leaving the app pauses the round.
- **Test:** a first-time player clears a fence within 60 seconds.

### Keyboard and gamepad (browser demo)

| Action | Keyboard | Gamepad |
|---|---|---|
| Steer | A / D or ← / → | Left stick |
| Lengthen / shorten (hold) | W / S or ↑ / ↓ | RT / LT |
| Gait up / down | E / Q | RB / LB |
| Jump | Space | A |
| Camera, map, restart | C, Tab, R | Y, Back, Start menu |

## 4. Gaits

| Gait | Speed | Stride length | Min turn radius |
|---|---|---|---|
| Walk | 1.7 | 1.8 | 2.4 |
| Trot | 3.7 | 2.6 | 4.6 |
| Canter, collected | 4.7 | 3.1 | 4.9 |
| Canter, working | 6.25 | 3.6 | 6.8 |
| Canter, forward | 8.0 | 4.2 | 10.5 |

- Canter is continuous between collected and forward, and the stride changes gradually.
- Animation, hoofbeats and vibration follow the stride exactly.
- `gameplay/horse/horse_tuning.gd` holds the live values.

## 5. Jumping

### Takeoff
- Each stride has one takeoff footfall. On approach, the game knows where each coming one will land.
- **Jump** means "take off at the next footfall". Pressed one stride early, the horse leaves long.
- The ideal takeoff comes from the jump arc, so it moves with speed: about 1.1 × height in front of a vertical, closer for spreads.
- With no room for a full stride, the horse adds a short one and jumps less well, or stops if unbalanced.

### Result
- The horse flies a real arc. **A pole falls when a hoof passes under its top.** There is no dice roll.
- At working canter the clean window around the ideal spot is about -0.8 to +0.9 m for a 1.35 m vertical and -0.55 to +0.9 m for an oxer.
- **Refusal:** a takeoff far too long, a very crooked approach or too little speed for the fence.
- **Run-out** if the horse passes the line of the fence outside its wings.
- **Fall**: in the ring only. Going through the rails, pecking on landing, a stop at pace or a turn too sharp for a loose seat puts the rider on the floor and ends the round. The horse is never hurt. One press and you are back at the start.
- The rider can ask for a slight turn in the air.

### Riding help
| Setting | Shown |
|---|---|
| Full (default) | Takeoff box and a bar for each coming stride |
| Box only | Takeoff box |
| Off | Nothing |

### Difficulty
A beginner should clear low fences and 1.60 m should stay hard. Height does most of the work. The horse also helps more in low classes (`stride_adjust`). Check with the automatic rider, clear rate per fence:

| Rider | 1.00 m | 1.30 m | 1.60 m |
|---|---|---|---|
| Never adjusts the stride | 95% | 80% | 55% |
| Skilled | 99% | 97% | 92% |

## 6. Rules and scoring

All built in `gameplay/scoring/round_state.gd`.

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
- Time allowed = `ceil(track length / 5.83)`, which is 350 m/min. FEI Art. 258.1.4 permits this for outdoor arenas of this size, and it lets a tidy round at working canter go clear on time.
- Ride between the flags, red on the right and white on the left.
- **Jump-off:** clear riders only. Shortened course, against the clock. Fewest penalties wins, then fastest time.

### The jump-off class (built)

The round most people play: `ui/jumpoff.gd`, `ui/screens/round_picture.gd`.

- Five riders in a drawn order. The first time you go last and know what you need. After that you may go anywhere, and riders after you can still beat you or have a rail down.
- What stands when you go in decides how to ride. A slow clear leading: a tidy round wins. A clear under 31 s leading: only the quick, risky lines do.
- The other riders' times, faults and splits come from rounds ridden by the test riders. Each has a style, which decides how often they have a rail down.
- Winning moves you up a class, four in all. The count of classes won running ends with the first one lost. Starting over part way through is a lost class.
- The round ends on a photograph of its best jump, or of the fence that went wrong, with the time and the standings on it. It says where the time went: the stretch where the leader, or your own best, was quickest against you.
- The course (`levels/courses/jumpoff.json`) has eight jumps and asks two questions: from 4 to 5, turn between the wall and the first fence or go round the first; from 6 to 7, turn inside the second or go round it. The first is worth about two seconds. A simulated rider with average hands goes clear less often on the inside; one with good hands loses nothing.
- After a fence moves or the riding changes, raise `VERSION` in `ui/jumpoff.gd` and ride the rounds again with `levels/tools/ride_rounds.gd`, once for each style.

## 7. Ashbourne grand prix (built)

This is the browser demo course and the pattern for course data.


Arena **80 × 60 m** (x from -40 to 40, z from -30 to 30), grandstand on the south side (+z).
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
- Rough track length is 205 m, so time allowed is about 36 s. Compute it from the real track path.
- **Jump-off:** 1, 2, 4A-B, 5, 6, 7 (fence 3 removed).

Distance rule for new courses: `front rail to front rail = 3.6 × (strides + 1) + spread of the first fence`.

## 8. Riding school (about 3 minutes)

One idea at a time, one line of text each, no way to fail. A missed fence circles the horse back by itself. It can be skipped, and replayed from the yard.

| Step | Time | The player | On screen |
|---|---|---|---|
| 1. First jump | 20 s | Starts already in canter, straight at a 0.60 m cross-pole, full help | "Tap Jump when the box turns gold." |
| 2. Steer | 30 s | Rides through three pairs of flags to a second small fence | "Drag left and right to steer." |
| 3. Lengthen | 35 s | Meets a 0.80 m fence set so the stride arrives short | "Slide up. Put a bar in the box." |
| 4. Shorten | 35 s | The same, arriving long | "Slide down to wait." |
| 5. A line | 30 s | Two 0.90 m fences, four strides apart | "Hold your rhythm between them." |
| 6. First round | 45 s | Four fences with bell and clock | A clear round rosette for finishing |

Afterwards the school is a practice arena with single fences, lines and combinations.

## 9. Career: 24 courses

Six shows of four classes. The fourth class of each show is the feature, with a jump-off from show 2 on. Shows alternate between Ashbourne by day (odd) and a floodlit night arena (even).

| Show | Heights, classes 1 to 4 | Obstacles | What it teaches |
|---|---|---|---|
| 1 | 1.00, 1.00, 1.05, 1.10 | 6, 7, 7, 8 | Verticals, straight approaches, wide turns |
| 2 | 1.10, 1.15, 1.15, 1.20 | 8, 8, 9, 9 | Oxers, lines of five and six strides, the jump-off |
| 3 | 1.20, 1.25, 1.25, 1.30 | 9, 9, 10, 10 | Doubles, four-stride lines, walls and planks |
| 4 | 1.30, 1.35, 1.35, 1.40 | 10, 10, 11, 11 | Short and long lines, roll-back turns, triple bar |
| 5 | 1.40, 1.45, 1.45, 1.50 | 11, 11, 12, 12 | Trebles, bending lines, angled jump-off turns |
| 6 | 1.50, 1.50, 1.55, 1.60 | 12, 12, 12, 13 | Everything, ending in the 1.60 m grand prix |

**Stars per course:** 1 for finishing on 8 faults or fewer, 2 for a clear, 3 for a clear within 92% of the time allowed (in a jump-off class, for winning it).
One star opens the next course. Six of a show's twelve stars open the next show. 72 stars in all.

**Course building rules**
- Same data format as `levels/courses/grand_prix_01.gd`.
- Spread is about equal to height, never over 1.70. Turns at least 9 m radius. At least 11 m straight before a fence.
- Related distances use the rule in section 7. Shows 4 to 6 may shorten or lengthen a line by up to 0.8 m.
- Every course: the skilled automatic rider goes clear inside the time allowed before it ships.

### Horses
Four horses that ride differently. Their names and characters are now in `horses.md`. The table is how they ride in the career.

| Horse | Character | What changes | Joins |
|---|---|---|---|
| Juniper | Honest and steady | The base values | Start |
| Comet | Quick and nimble, less careful | Faster canter, tighter turns, smaller margin | Show 3 |
| Bramble | Careful but cautious | Bigger margin, needs a straighter approach and more pace | Show 4 |
| Atlas | Huge stride and power, wide turner | Longer stride, more takeoff power, wider turns | Show 6 |

Differences must be felt within one round, and every horse must be able to clear every course.

## 10. Daily course

- A new course each day, the same for everyone, changing at midnight UTC.
- The date picks from a shipped pool of at least 365 courses, each checked by the automatic rider. No server.
- Height by weekday: Monday 1.10, rising by about 0.05 a day to 1.40 on Sunday.
- Same horse (Juniper) and riding help (Box only) for all.
- The **first round of the day** is the ranked one, on a Game Center daily leaderboard: fewest faults, then time.

## 11. Rewards

Everything is earned by riding. No coins, no random prizes, no timers, and nothing is ever taken away.

| Reward | How | Why it brings players back |
|---|---|---|
| Rosettes | Each class, by placing, plus a clear round rosette | A wall in the yard that fills up |
| Stars | Section 9 | Opens courses, shows and horses; old courses are worth replaying |
| Tack room | A new coat marking, saddle pad, jacket or plait every 6 stars | Always something a few rounds away |
| Partnership | Rounds ridden on a horse raise its bond through 5 levels: looks and small mannerisms | A horse that feels like yours. No riding advantage |
| Ghost | Ride against your own best round in jump-offs and the daily | A rival that is always just beatable |
| Week rosette | Ride the daily on any 3 days of a week | A habit without a streak to lose |

The result screen always shows the nearest reward ("2 stars to the green saddle pad"). One optional daily reminder, off unless the player turns it on.

## 12. Camera and display

- **Ride:** 5.5 m behind, 3.0 m up, eased follow, looking slightly toward the next fence. The fence and the ground before it stay visible between the two thumbs.
- **Jump:** slight pull-out and dip, no cut.
- **Replay:** fixed long-lens TV cameras with automatic cuts, slow motion on the last fence or a knockdown, and a button to save or share the video with the game's name on it.
- **HUD:** time, faults and next fence across the top, stride gauge above the strip. Text readable on a small iPhone. Nothing covers the approach.

## 13. Needed from other roles

- **Gameplay:** touch controls and vibration, latched stride strip, difficulty targets, horse traits, circling penalty, 6 s rebuild, jump-off, ghost, recorded replay.
- **Levels and UI:** yard, career map, riding school, tack room, phone layout, 24 courses, daily pool, saved progress, share and privacy screens. Every course, horse and look has an id, and one access table in the data decides what is open.
- **Art and sound:** floodlit night arena, three more coats, tack and jacket looks, rosettes, lighter phone version of Ashbourne. Every asset needs its licence and credit recorded.
- **Tech:** iPhone build; 60 fps on a recent iPhone and 30 on an older one without heat; pick the renderer on a real device; Game Center and saves.

## 14. Not in the first release

Cross country (the first big update: solid fences, gallop, stamina, optimum time, with its own design), stable care, breeding, multiplayer, rider's-eye camera, weather, water jump, falls, voiced announcer.
