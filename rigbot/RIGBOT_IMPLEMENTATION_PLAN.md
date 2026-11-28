# RIGBOT: NOCLIP — Implementation Plan (Revision 5)

**Event:** Hack Club Haven, Srinagar, November 28–29, 2026. Theme: **Bounce Back**.
**Team:** Abeer (code, Blender), Teammate 2 (voice, audio, table), Teammate 3 (2D art, set dressing, QA, itch.io and Podium).
**Engine:** Godot 4.7, GDScript 2.0, Jolt physics, Compatibility renderer. Desktop build (Head-to-Head) plus a web build for itch.io (Solo).
**Project folder:** `C:\Users\Abeer\Desktop\Projects\godotgamejam\game-jam\rigbot`. The git repo is the parent folder `game-jam`, pushed to GitHub at `abxn4r/game-jam` (branch `main`). The copy in `Desktop\Projects\Game\rigbot` is an old backup; don't edit it.

**Revision 5 (Nov 28, afternoon)** adds **the pitch in simple points** (read it first), a fuller description of **bouncing back to the real world** (section 6), **section 5A** listing every built feature the plan didn't mention before, the downloaded **open world maps** (section 8), and roadmap progress (step 1 done, step 3 coded).

**Revision 4 (Nov 28, midday)** builds on Revision 3 (the maze design written during the night's coding session) and brings it in line with the code as it stands, including Head-to-Head, which is now built. It adds **Act 4: The Return**, where escaping the Backrooms drops you into the real world and your opponent can bounce you back, the new downloaded sounds and models, and a step-by-step roadmap. Every number here was read from `autoload/tuning.gd`; where Revision 3 had a different value (Reject speeds, trapdoor count), the code wins.

Older plans, in `C:\Users\Abeer\Desktop\Projects\Game\`: `RIGBOT_IMPLEMENTATION_PLAN.md` (Revision 3, maze), `.v2-backup.md` (Revision 2, octagon arena with the Stagehand), `.v1-backup.md` (Revision 1). The arena code is in `Game\backups\rigbot_phase1_arena.zip`. Section 15 lists what was dropped and what carried over.

**Design rules kept from Revision 3:** no split screen; plain, readable UI with no full-screen VHS or chromatic-aberration filter; no Backrooms wiki entities, almond water as a core item, or Kane Pixels imagery; real CC0 textures and models plus our own Blender work.

When the plan and the code disagree, the code wins and this file gets updated.

---

## The pitch (in simple points)

**In one line:** two meme cats race to escape the Backrooms and bounce back to the real world, but only one of them makes it.

**The story**
- Rigbot is a TV game-show host. His show got cancelled so hard it fell out of reality into the Backrooms: an endless maze of yellow office rooms.
- He's still running the show from in there, and you're his contestants: rubber meme cats.
- The only way back to the real world is through the **ON AIR door**.

**What you do**
- Find **3 tapes** hidden in the maze.
- Bounce off the walls to build speed: every bounce makes you **12% faster**.
- Smash the ON AIR door at full speed to break it open.
- Go through, and get back to the real world before your opponent drags you back in.

**How it plays**
- You drive a bouncy ball-shaped cat. **W/S** drives, **A/D** steers, **SPACE** slams forward, **SHIFT** uses an item, **TAB** shows the map.
- Padded walls fire you back faster, so corridors turn into pinball runs.
- The door only breaks at **14 m/s**, so you have to bounce your way up to speed.

**How you compete**
- Ram the other cat hard and you **steal one of its tapes**.
- Knock the other cat into a monster for a "SERVED!" moment.
- Prop boxes give you tricks: walk through walls, freeze your opponent, flatten monsters or super-slam.
- **Whoever is behind gets better items**, so nobody is ever out of it.

**What's scary**
- **The Rejects:** grey cats from cancelled seasons that hunt whoever is winning. If one touches you, you're flung back to the start and drop a tape.
- **The Fan:** a cardboard cutout with a drawn smile. It only moves when nobody is looking at it. In the dark, it doesn't care.
- **Rigbot rigs the set live:** walls rise in front of you, sections of the maze spin, trapdoors open, the lights die, the floor floods. Every rig is aimed at the leader.
- If you get caught, the jump scare plays **on your screen only**, while your opponent watches you jump.

**Bouncing back, everywhere**
- **Off the walls:** every bounce makes you faster.
- **Back to the start:** caught by a Reject, you're flung up through the ceiling and land on your spawn pad.
- **Up from below:** fall through a trapdoor into the flooded floor, then hit a trampoline to bounce back up into the maze.
- **Back to the real world:** break the door and you're out (the finale, below).
- **Back into the Backrooms:** your opponent can steal a tape in the real world and you get pulled back in.

**The finale: The Return**
- Breaking the door opens a rift. You land in the **real world**: a bright, normal TV studio.
- You're not home yet. Stand on the glowing **ON AIR mark** for 2 seconds to stay real.
- Your opponent can follow you through. If they steal a tape, you start glitching, and after 4 seconds the Backrooms pull you back in.
- The longer anyone stays, the more the Backrooms leak in: the walls turn yellow, the lights flicker and monsters crawl through the rift.
- First cat to hold the mark escapes. The other one stays in the Backrooms.

**How you play it**
- **Head-to-Head:** one player per laptop, two laptops facing each other on the table. Each player sees their own screen, hears their own scares, and watches their opponent react.
- **Solo vs The Intern:** play against Rigbot's unpaid intern bot. This is the version on itch.io.
- When nobody is playing, bots play each other on the title screen.

**Why it's different**
- Most Backrooms games are a lone survivor hiding in silence. This one is a **race and a fight**, with a host who talks, roasts you and rebuilds the maze while you're in it.
- The maze is never the same twice, and it changes while you play.
- Getting caught isn't death. You get **bounced back**, which fits the theme and keeps every match close.
- It's scary, then funny: every scare is followed by a laugh track and a Rigbot joke.

**15 seconds, out loud:** "You're cats stuck in the Backrooms on a game show run by a TV that's lost it. Grab three tapes, smash the ON AIR door, and bounce back to the real world. But your opponent can follow you through and knock you right back in. Oh, and don't turn your back on the cardboard fan."

---

## Contents

0. The pitch (above)
1. Decisions locked
2. The game in plain words
3. Match flow and timing
4. Modes, screens and controls
5. What's built (system reference)
5A. Built details not covered in section 5
6. NEW: Act 4, The Return (bouncing back to the real world)
7. Audio
8. Art and assets
9. Voice lines
10. Known issues
11. Implementation roadmap (what to do next, in order)
12. Testing checklist
13. Table setup and pitch
14. Risks
15. What changed from Revision 2
16. Open decisions

---

## 1. Decisions locked

| Topic | Decision |
|---|---|
| Name | **RIGBOT: NOCLIP**. Rigbot is the TV host. Tagline: "The game show fell out of reality." |
| Core | 1 vs 1 race through a Backrooms maze. Collect 3 tapes, break the ON AIR door, get back to the real world. Walls bounce you back faster; ramming the other cat steals tapes. |
| Worlds | **Three layers**, all "bounce back": the **Flooded Floor** below (fall through a trapdoor, trampoline back up), the **Backrooms** maze, and the **Real World** studio behind the ON AIR door (Act 4). |
| Contestants | Meme cats (Mog, Gigachad, Brow, Meowl, Chonk, Hola, Sarge) and The Intern (bot). Small mass/force differences. |
| Threats | **Rejects** (cancelled-season cats that hunt the leader) and **the Fan** (a cardboard cutout that moves only when no camera sees it). |
| Host | Rigbot rigs the set every 15–20 s around the leader, always telegraphed. |
| Headline mode | **Head-to-Head**: one player per laptop, two laptops on one phone hotspot. Desktop build only. |
| itch.io mode | **Solo vs The Intern** (the browser can't do Head-to-Head). Attract mode runs bot vs bot. |
| Input | One player per keyboard; WASD and arrows both drive the same cat. No shared-keyboard mode. |
| Tone | Horror-comedy, teen-safe. No gore, no death. Getting caught means being flung back to your start or losing a tape. |
| Match length | About 2–3 minutes (hard cap 3:00, plus The Return if it starts). |

---

## 2. The game in plain words

**What you do:** you're a cat stuck in an endless yellow office maze that's secretly a TV set. Eight tapes are hidden around the maze. Grab 3, then smash the ON AIR door at full speed to break out. On the other side is the real world, but you're not safe until you stand on the ON AIR mark, and your opponent can follow you through and knock you back in.

**How it moves (the physics):** your cat is a ball. You drive forward and steer (W/S and A/D). Every time you hit a padded wall you bounce off **12% faster** (up to 26 m/s), so a corridor becomes a pinball run. SPACE is SLAM, a dash forward. To break the door you need 14 m/s, which you only get by bouncing a few times first.

**How you compete:** ram the other cat at 9 m/s or more and you **steal one of its tapes**. Knock it into a Reject and you get "SERVED!" credit. Items from prop boxes let you phase through walls, freeze the other cat, flatten Rejects or super-SLAM. The cat that's behind gets better items.

**What scares you:** Rejects walk the maze toward the leader; touch one and you're flung up through the ceiling and dropped back on your start pad, one tape lighter. The Fan creeps up only when no one is looking at it, and in the dark it doesn't care. Rigbot turns the lights out, floods the floor, moves walls, opens trapdoors and swaps your positions. When the clock runs long, the lights go out for good.

**Why it's fun:** it's a race and a fight at the same time. You can win by being fastest, or by mugging the leader for tapes right before the door. The maze keeps changing, so nobody can memorize it, and the scares hit the person who's winning.

---

## 3. Match flow and timing

| Phase | When | What happens |
|---|---|---|
| Cold open | 0:00 | Rigbot intro, "find 3 tapes · break the ON AIR door", 3-2-1, BOUNCE! |
| **Act 1** | 0:00–0:50 | Collect tapes. One Reject wanders from the center. Rig Board first fires at 0:20, then every 20 s. |
| **Act 2** | from 0:50 (`ACT2_AT`) | Second Reject spawns far from both cats, **the Fan wakes up**, lights start flickering. |
| **Act 3** | when anyone has 3 tapes | Door arms (red light pulses), Rejects speed up to 6.2 m/s, rigs every 15 s, a third Reject spawns. The door dodges one cell sideways the first time a 3-tape cat gets within 7 m. |
| **Act 4: The Return** (new) | a 3-tape cat breaks the door and crosses into the studio | Section 6. Up to 25 s. |
| Overtime | 2:30 (`OVERTIME_AT`) | Lights out permanently, Rejects 15% faster |
| Hard cap | 3:00 (`HARD_CAP`) | Most tapes wins, tie = "CANCELLED". **Paused while The Return is running.** |
| Ending | | Winner escapes; the loser's lights go out and the Fan scare plays on their screen |
| Results | | Winner, time, superlatives (most bounced back, pinball, top speed). SPACE/ENTER rematch. |

Typical match: 1:30–2:30. Attract mode starts after 25 s idle.

---

## 4. Modes, screens and controls

**Flow:** title (bots driving around a live maze) → mode select → cold open → match → ending → results → rematch. Esc pauses. F3 debug overlay.

| Key on mode select | Mode | Build |
|---|---|---|
| ENTER / SPACE | **Solo vs The Intern** | Web + desktop |
| H (on laptop A) / J (on laptop B) | **Head-to-Head**: H hosts, J joins | Desktop only |
| S | Scares on/off (per laptop) | Both |

| Action | Keys |
|---|---|
| Drive / reverse | W / S or Up / Down |
| Steer | A / D or Left / Right |
| SLAM | Space or Enter |
| Use item | Shift or E |
| Map | Tab |
| Pause | Esc |

Each player's keyboard is theirs alone, so laptop-keyboard ghosting isn't a problem.

---

## 5. What's built (system reference)

Every number below lives in `autoload/tuning.gd`.

| System | File | What it does | Key numbers |
|---|---|---|---|
| Cat | `scripts/cat.gd`, `cat_visual.gd` | Invisible sphere does the physics; the meme cat model is visual only. Drive/steer, SLAM, wall bounce, tape carry/drop, bounce-back, ghost (noclip), size, ice. Input from keyboard, bot or network through the same interface. | radius 0.55, force 30, max drive 9 m/s, wall mult 1.12, min exit 6, cap 26, SLAM 9 / 0.9 s, steal at 9 m/s |
| Maze | `scripts/maze.gd`, `maze_mesher.gd` | 11 × 11 grid from a seed, mirrored left/right, 20% extra openings, two 2 × 2 halls per side. Walls can move at runtime. Builds floor, ceiling lights, walls, trapdoors, studio, dressing. | cell 5.5 m, wall 3 m, 6 random trapdoors |
| Tapes and prop boxes | `scripts/pickups.gd`, `items.gd` | 8 tapes (mirrored, two in the middle column). 4 prop boxes respawn every 20 s. | need 3 tapes |
| Items | `scripts/items.gd` | NOCLIP (3 s through walls), LAUGH TRACK (flattens Rejects in 12 m), CUE CARD (freezes the other cat 1.5 s), SPRING (next SLAM × 2.2). The trailing cat gets more NOCLIP and CUE CARD. | |
| ON AIR door | `scripts/on_air_door.gd` | Breaks only for a 3-tape cat at ≥ 14 m/s. Dodges one cell once when a 3-tape cat gets close. | |
| Rejects | `scripts/reject.gd` | Walk the maze toward the leader within 4 cells of path. Touch = bounce back to start + lose a tape. Ram at ≥ 11 m/s = flattened 5 s. | 4.6 → 6.2 m/s |
| The Fan | `scripts/fan.gd` | Moves at 9 m/s only when no player camera sees it (raycast check); in the dark it always moves. Touch = drop a tape, frozen 0.8 s, scare. | |
| Rig Board | `scripts/rig_board.gd` | Targets the leader. REROUTE (raise a wall ahead, sink one elsewhere), TURNTABLE (rotate a 3 × 3 block), TRAPDOORS (3 ahead), LIGHTS OUT (8 s), WET FLOOR (ice 10 s), SIZE SWAP (12 s), SWAP (teleport cats), one COMMERCIAL per match (fake ad, maze shuffled behind it). All telegraphed 1.2 s with orange walls and a siren. Maze connectivity is repaired after every change. | first at 20 s, every 20 s / 15 s in Act 3 |
| Flooded Floor | `scripts/flooded_floor.gd` | Pool room under the trapdoors; three trampolines bounce you back up through a ceiling hatch. | y = −12 |
| Show director | `scripts/show_director.gd` | Acts, overtime, Rejects, the Fan, escape check, and all feedback (sounds, sparks, popups, barks, banners, scares). | |
| Camera, HUD, minimap | `scripts/chase_camera.gd`, `ui/hud.gd`, `ui/minimap.gd` | Chase camera behind your cat; your tapes, speed and name bottom-left, opponent top-right, timer and next-rig countdown top, minimap bottom-right. | |
| Screens | `scripts/ui/screens.gd` | Title, mode select, lobby, results with superlatives, pause, fake ad, scare layer, fades. | |
| Bot | `scripts/bot_driver.gd` | The Intern: BFS over the maze grid toward tapes, then the door; uses items. | thinks every 0.15 s |
| Network | `autoload/net.gd`, `scripts/net/*` | Host runs everything. Client sends input every tick; host sends snapshots at 30 Hz (kept under the 1,392-byte MTU), reliable "world" ops for wall changes plus the full wall grid every 2 s, and relayed events so both screens play the same feedback. Rematch from either laptop. On disconnect the host's Intern takes over and the client returns to title. Live cut-in: during a rig, your screen briefly cuts to the other player's camera. | |
| Self-test | `main.gd` | `-- --autotest [--shots]` plays a bot match and saves screenshots to `screenshots/godot/`. `tools/net_test.ps1` runs host + client. | |

---

## 5A. Built details not covered in section 5

Everything here is in the code already. It's listed so the team knows it exists and can tune or demo it.

### Movement and fighting

| Feature | How it works | Number |
|---|---|---|
| Bounce combos | 3+ wall bounces in a row pop **TRIPLE BOUNCE**, **QUAD BOUNCE**, **PINBALL WIZARD**, then "x6 BOUNCE" and up. Rigbot barks at 3. The popup now replaces itself as the count rises instead of stacking (fix from Nov 28, section 10). | |
| Grazing walls | Hitting a wall at a shallow angle slides along it instead of bouncing | below 2.5 m/s into the wall (`WALL_MIN_NORMAL`) |
| Grip | While driving, sideways speed is removed so turns carve; grip switches off briefly after a bounce so the pinball feels loose | `GRIP` 5, off for 0.4 s |
| Who hit whom | When two cats collide, the one moving harder toward the other is the attacker; it steals the tape | steal at ≥ 9 m/s |
| Dropped tapes | A stolen or knocked-out tape flies out of the cat and lands in the same cell, so anyone can grab it | |
| SERVED! | Knock the other cat into a Reject and you get the credit | within 1.5 s (`SERVED_WINDOW`) |
| Respawn safety | After being bounced back, a cat is invulnerable and a ring shows on the floor | 1.4 s |
| NOCLIP safety | If NOCLIP runs out while you're inside a wall, you pop out to the middle of the nearest cell | |
| SIZE SWAP physics | Mass scales with size squared, so the giant cat really is harder to push | |

### Threats

| Feature | How it works | Number |
|---|---|---|
| Rejects wander | When nobody is within 4 cells of path, a Reject wanders slowly instead of hunting | 2.6 m/s wander, catch distance 1.15 m, 3 s cooldown between catches |
| Rejects in overtime | 15% faster than their Act 3 speed | |
| The Fan's targets | Only hunts human players (never the Intern), except in attract mode | |
| The Fan's touch | Drops one of your tapes, freezes you 0.8 s, then 2 s of safety; it vanishes and reappears more than 18 m away; 6 s cooldown | |
| The Fan in Head-to-Head | On the client laptop it snaps to its new position instead of sliding. It only moves when unseen anyway, and the snapping is creepier. | |
| Random trapdoors | Creak and wobble before they drop, then close again | creak 0.45 s, open 6 s |
| Trampoline landing | Bouncing up from the flooded floor drops you in a random safe cell: no open hole, no trapdoor, no Reject within 9 m | |

### Rigbot's show

| Feature | How it works | Number |
|---|---|---|
| Live cut-in | During a rig, your camera may cut to the other cat for a moment with a "● LIVE  <NAME>" tag, so you see where they are | 40% chance per rig, max 2 per match, not in autotest |
| Commercial break | The game pauses on both screens for a fake ad while the maze is shuffled behind it (5 walls opened, 5 closed, never next to a cat, then repaired) | 0.4 s + 2.4 s, once per match, after 0:45 |
| Rig targeting | The leader is the cat with more tapes; if the leader is on the flooded floor or out of play, the rig hits the other cat | |

### Screen, camera and feel

| Feature | How it works | Number |
|---|---|---|
| Chase camera | Sits behind and above your cat, looks ahead, is pulled in front of walls, widens with speed, shakes on impacts | 4.2 m back, 1.9 m up, FOV 70° → 82° |
| Hit-stop | The game freezes for a split second on big hits | 0.045 s; 0.08 s above 17 m/s |
| Ending slow-mo | The winning moment plays in slow motion | 0.35× for 1.2 s |
| Particles and rings | Sparks on every hit, dust on wall slams above 12 m/s, glowing rings on the floor for respawns and items | `CPUParticles3D` only |
| Shake only for you | Screen shake only plays on the laptop of the cat involved | |
| Atmosphere | Fog, filmic tone mapping and soft glow. The light turns blue-green on the flooded floor. Lights out drops the room to about 6% brightness. | |
| HUD details | Your speed turns yellow at door-breaking speed (14 m/s). The SLAM bar turns green when SPRING is ready. A red edge pulses when a Reject is within 9 m. The screen tints blue when you're underwater. A "CUT!" card shows while you're frozen by a CUE CARD. The event feed shows at most 3 lines. | |
| Minimap | Fills in the cells you've seen, plus up to 3 cells down straight corridors. Walls Rigbot just moved flash red. Hold Tab for the big version. | |

### Screens and flow

| Feature | How it works |
|---|---|
| Title | A real bot match in a fresh maze plays behind the logo |
| Attract mode | Starts after 25 s idle; any key returns to the title |
| Pause | Esc pauses; Esc resumes, Q goes back to the title |
| Ending | The camera follows the winner in slow motion. On the loser's laptop the lights go out and the Fan scare plays (human players only, never in attract mode). |
| Results superlatives | MOST BOUNCED BACK (caught 2+ times), TAPE THIEF, WENT SWIMMING (trapdoors), PINBALL (longest bounce combo), TOP SPEED |
| Debug | F3 overlay with fps and match state |

### Head-to-Head details

| Feature | How it works |
|---|---|
| Finding the host | The host broadcasts a beacon on UDP 7778 every 0.5 s; the client joins the first one it hears. Fallback: `rigbot.exe -- --join=<host IP>`. |
| Lobby | Shows the host's IP; Esc cancels |
| Disconnect | The client returns to the title; on the host, the Intern takes over the missing cat and the match finishes |

---

## 6. NEW: Act 4, The Return (bouncing back to the real world)

### The idea

Breaking the ON AIR door no longer ends the match. It tears a **rift back to the real world**. The cat that broke through lands in a bright, normal TV studio, but it isn't home until it claims the **ON AIR mark** on the stage. The other cat can follow through the rift and **bounce it back into the Backrooms**. The longer anyone stays, the more the Backrooms leak into reality.

This is "Bounce Back" as the finale: you bounce back to the real world, and you can get bounced back out of it.

**Today (before this is built):** the match ends the instant a 3-tape cat crosses the broken door line (`show_director._escape()`). The studio behind the door is a small white backdrop room (`maze._build_studio()`, 16.5 × 9 m, 3 cells wide).

### Why it makes the game better

- **The theme becomes the climax.** The whole match builds to literally bouncing back to reality.
- **The ending stays competitive.** Today, the first cat through the door wins at once. With The Return, the trailing player gets one last chance to steal a tape and drag the leader back. That's the moment the crowd at the table shouts.
- **Two worlds, side by side.** The bright studio against the dim yellow maze reads instantly, even from across the room. In Head-to-Head each laptop is lit by its own cat's world, so the two screens can be in different realities at once.
- **It reuses what exists:** the studio builder, the door, tapes and stealing, the Rejects, the light flicker, and the fling-and-land pattern from the bounce-back and trampolines.

### How it plays, step by step

1. **The break.** A cat with 3 tapes hits the ON AIR door at 14 m/s or more. The door flies off and the screen glitches. Rigbot: "You're out! ...Wait, that's not my studio carpet."
2. **The landing.** The cat crosses into the real world: white floor, studio lights, a cardboard audience, Rigbot's TV glowing normal teal. The lighting on that player's laptop switches from yellow and dim to bright and neutral.
3. **The claim.** The glowing ON AIR mark sits in the middle of the stage. Stand on it and a ring fills around your cat. 2 seconds in total (you can leave and come back) and you're home.
4. **The chase.** The rift stays open. The other cat can drive through without any tapes. In the studio it can ram the runner at 9 m/s or more to steal a tape.
5. **The glitch.** Any cat in the studio with fewer than 3 tapes starts glitching: it flickers and a "GLITCHING 3…2…1" warning shows. After 4 seconds the Backrooms pull it back through the rift, and it lands in front of the door. So a runner who loses a tape has 4 seconds to steal it back.
6. **The leak.** From 6 seconds in, the studio starts to rot: wall panels turn yellow one by one, the lights flicker and the hum fades in. Rejects crawl out of the rift (one at 6 s, then every 8 s, max 2).
7. **The end.** The first 3-tape cat to fill the ring escapes, with a white flash, applause and Rigbot back to normal. The loser's lights go out and the Fan scare plays on their screen. If nobody claims the mark within 25 seconds, the rift snaps shut: both cats are stuck, and the most tapes wins.

### Rules

| Rule | Value (`tuning.gd`) |
|---|---|
| Starts when | A cat with 3 tapes crosses the broken door line into the studio. `Game.set_act(4)`, banner "THE RETURN", Rigbot line `return_start`. The hard cap is paused. |
| The Real World | The studio behind the door, enlarged to a **3 × 2 cell arena (16.5 × 11 m)**. Bright white floor, plaster walls, studio lights, cardboard audience cutouts, cameras (`boom_mic`, `set_flat`), and Rigbot's TV in normal teal. No maze walls. |
| The ON AIR mark | Glowing X at the stage center (`decal_target.glb`), radius 1.6 m. **Hold it for `RETURN_HOLD` = 2.0 s** (total, not in a row). A ring fills around the cat. |
| Who can claim | Only a cat **with 3 tapes**. You need all three to "stay real". |
| Contested | If both cats are on the mark, nobody's progress moves. |
| Following | Once The Return starts, the rift is open to **anyone**: the other cat doesn't need tapes to enter. |
| Glitching | A cat in the studio with fewer than 3 tapes **glitches** (VHS tear on it, flicker) and is pulled back through the rift after `RETURN_GRACE` = 4 s. It reappears in the cell in front of the door with a bounce (`bounce_back`-style fling, but to the door cell, not the start pad). |
| Bouncing someone back | Ramming at ≥ 9 m/s **steals a tape** (existing rule). A runner who drops to 2 tapes starts glitching and gets pulled back in 4 s unless it steals one back. A follower who reaches 3 tapes becomes able to claim the mark. Being knocked back across the door line also sends you back into the maze (physically). |
| Claim progress | Kept while you stay in the studio. Reset to 0 when you're pulled back. |
| The leak | From `RETURN_LEAK_AT` = 6 s: the studio walls turn yellow panel by panel (swap to `mat_paper`), the lights flicker, the hum fades in. At 6 s and every 8 s after, one Reject crawls out of the rift (max 2). A Reject touching you in the studio = pulled back + lose a tape. |
| Win | First 3-tape cat to fill 2.0 s on the mark **escapes**: white flash, studio audience cheer, Rigbot back to normal. The loser's screen: lights out, Fan scare (existing ending). |
| Timeout | `RETURN_TIME` = 25 s without a claim: the rift snaps shut, both cats are left in the Backrooms, the most tapes wins (tie = CANCELLED). |
| Per-laptop look | Each laptop sets the lighting from **its own cat's world**: bright, neutral and warm in the studio; yellow and dim in the maze (`main._update_atmosphere`). So each player sees their own reality. |

### How to build it

| Part | Where | Notes |
|---|---|---|
| State | `show_director.gd` | Replace the instant `_escape()` with `_start_return(cat)`. Track `claim[slot]`, `glitch_since[slot]`, `return_t`, `leak_level`. Escape = `claim ≥ RETURN_HOLD`. Pause `HARD_CAP` during Act 4. |
| Arena | `maze._build_studio()` | Widen to 3 × 2 cells. Add the mark, the audience, lights and dressing. `studio_point()` stays the landing spot. Keep everything simple boxes plus existing props. |
| In-studio test | new `maze.in_studio(pos)` | `pos.z < door line`. Used by the director, the HUD and the atmosphere. |
| Pull back | `cat.gd` new `pull_back_to(cell)` | Like `bounce_back()`, but lands at `cell_center(door_cell()) + 1.5 m south`, keeps velocity 0, 0.5 s input lock. |
| Leak | `maze.gd` new `set_leak(level)` | Swap studio wall materials in steps; reuse `set_flicker`. |
| Rejects in the studio | `reject.gd` | The studio isn't on the grid: inside it, steer straight at the target instead of BFS. |
| Bot | `bot_driver.gd` | Act 4 goals: with 3 tapes, drive to the mark; without, chase the runner and ram it (SLAM when lined up). |
| HUD | `hud.gd` | Claim ring above each cat (world-space), "THE RETURN 0:25" timer, a "GLITCHING 3…2…1" warning when you're about to be pulled back. |
| Network | `net_sync.gd`, `net.gd` | Add act 4 state, `claim[2]`, `glitch[2]`, `return_t` and `leak_level` to the snapshot. Relay `return_started`, `pulled_back`, `claimed` events. |
| Events | `autoload/events.gd` | `return_started(cat)`, `pulled_back(cat, reason)`, `claim_progress(cat, value)`, `rift_closed()` |
| Model (later) | Blender | Use the **lift** from `backrooms_another_level.glb` as the rift frame: lift doors open onto the studio. Until then, the broken ON AIR door is the rift. |

**Cost:** about 3.5–4 h including the network and the bot. A rough single-player version (state, arena, mark, pull-back) is about 2 h; do that first and play it.

### New tuning constants

| Constant | Start value | What it does |
|---|---|---|
| `RETURN_HOLD` | 2.0 s | Time on the mark to escape |
| `RETURN_MARK_RADIUS` | 1.6 m | Size of the mark |
| `RETURN_GRACE` | 4.0 s | Time a cat with < 3 tapes can stay before being pulled back |
| `RETURN_TIME` | 25.0 s | Length of The Return before the rift shuts |
| `RETURN_LEAK_AT` | 6.0 s | When the leak and the first Reject start |
| `RETURN_REJECT_EVERY` | 8.0 s | Time between Rejects from the rift (max 2) |

### What the real world looks like (open decision)

| Option | What | Pros | Cons |
|---|---|---|---|
| **A. TV studio** (planned) | The existing studio, widened and dressed: white floor, lights, cardboard audience, cameras, Rigbot's TV | Fits the game-show story; built from boxes and props we already have; cheap on the demo laptop | Less of a surprise |
| **B. The outdoors** | The rift opens onto daylight: grass, sky and trees, using `forest_tunnel-maze.glb` as the scenery around the stage (section 8) | Huge contrast with the Backrooms; "real world" at a glance | Needs scale fixing and decimating in Blender; adds about 2 MB; CC-BY credit |
| **C. Both** | Studio stage, with the back wall open onto the outdoor view | Best of both | Most work; do only after A plays well |

Build A first. B or C is a Blender and dressing job on top of it, with no gameplay change.

---

## 7. Audio

### What's in the game

22 generated SFX in `assets/audio/sfx/` (made by `tools/gen_sfx.py`): bounces, hits, SLAM, buzzer, beeps, card slam, crowd "ooh", hum loop, noclip, respawn, shockwave, squeak, static, TV babble, wall slam, aura ding. One music track: `assets/audio/music/elevator_loop.wav`. Buses: Voice, Music (ducks under voice), SFX, Ambience.

**Gaps:** the scare uses static plus a pitched-down wall slam (no real sting), there's no horror music for the late game, and there are no recorded voice lines (Rigbot uses TV babble plus captions).

### New sounds (downloaded, in `reference/sound/`)

| File | Measured | Use | Game file name |
|---|---|---|---|
| `Scary music (sound effect).mp3` | 4.3 s, loud (−1 dB peak) | Jump-scare sting in `screens._on_scare`, replacing static + wall slam. Normalize to −3 dB peak. | `sfx/scare_sting` |
| `Haunting Eerie Sound Effect.mp3` | 8 s, quiet swell | "Something's near": a Reject within 2 cells, the Fan waking, lights out. Max once per 10 s. | `sfx/eerie_swell` |
| `This Might Make You Lose Your Sanity Liminal Space Horror.mp3` | 3:21, starts silent, builds | Late-game music: replaces the elevator loop in Act 3 and overtime; also the title and attract mode. Trim to a ~60 s loop, convert to `.ogg`. | `music/horror_loop` |
| (needed) studio cheer + bright sting | | The Return win | `sfx/studio_cheer` |
| (needed) rift whoosh + glitch | | Entering / being pulled back | `sfx/rift` |

**License problem:** all three downloads were ripped from YouTube with a converter and have no author or license. Use them as **placeholders** under the generic names above, then before submission either find the source and its license, or swap in CC0 sounds from Freesound or Pixabay with the same file names (no code change).

---

## 8. Art and assets

### Built

Cats (8 GLBs + face textures), Rigbot TV, RIGBOT.EXE, room pieces (octagon, door wall, hall segment, light bars, pillar), the ON AIR door, tapes, trampolines, set flats, spawn pad, boom mic, applause sign, ~25 props (desk, chairs, cabinets, cutout, wet floor sign, boxes, balloons, bomb, crown, almond water, …). Poly Haven furniture (CC0). ambientCG materials: carpet, wallpaper, ceiling, concrete, padding, plaster, plywood, pool tiles, white tiles, cardboard. Kenney particles. Blender source: `blender/rigbot_assets.blend`.

### Downloaded, not yet used (`reference/downloaded assets/`, all Sketchfab CC-BY 4.0)

| File | Use | Notes |
|---|---|---|
| `backrooms_another_level.glb` (Huuxloc, 27.9k tris) | **The lift → the rift** (Act 4); columns as obstacles in the 2 × 2 halls; plugs and vents as wall dressing; optionally the whole level as the title/attract backdrop (baked lighting, cheap) | Best of the four |
| `backrooms_vr.glb` (carlcapu9, 18.9 MB, 70k tris) | **Exit door and EXIT sign** over the ON AIR door; maybe the armchair and ceiling lamp | Extract pieces only; the whole file is over budget |
| `original_backrooms.glb` (Huuxloc) | Vents, plugs, skirting; maybe the stripe/dot wallpaper and carpet as new material sets | Recreates the original Backrooms photo; team decision (section 16) |
| `bacteria_-_kane_pixels_backrooms.glb` | **Don't ship.** Proportion reference only. | Kane Pixels' character; exclude from the public repo |

### Open world maps (downloaded Nov 28, `assets/models/open world/`, Sketchfab CC-BY 4.0)

| File | Size | Triangles | What it is | Possible use |
|---|---|---|---|---|
| `forest_tunnel-maze.glb` (katydid) | 3.5 MB | 19k | A forest with tunnel paths, dirt ground and shallow streams | **The outdoor real world** for The Return (section 6, option B): scenery around the stage or seen through the studio's open back wall |
| `terrain_retextured.glb` (abhayexe) | 11.5 MB | 36k | A large terrain, about 850 × 815 m | Distant hills behind the real world, or the escape ending shot. Too big as it is: decimate and shrink its 8 textures, or skip it. |

**Problems to fix before use:**
- **Scale.** `forest_tunnel-maze` reports raw mesh sizes of thousands of units before its node transforms, so its real size has to be checked in Blender and set to 1 unit = 1 m.
- **Download size.** Together they're 15 MB against the 35 MB web budget. Textures go to 1024 px or smaller, and only the parts that are visible get exported.
- **Collision.** The forest's paths don't match the 5.5 m maze grid, so it's scenery only. The cats drive on our own flat stage floor.
- **Git.** These two files are **not committed yet**: they're excluded until we decide to use them, so the repo doesn't carry 15 MB of unused models.
- **Credits.** If used, both authors go in `CREDITS.md` with the link and license.

**Processing each piece:** in Blender, delete everything else → textures to 1024 px → 1 unit = 1 m → front faces +Z in Godot (Front view in Blender) → Decimate under 1,500 tris for props → apply transforms → origin at bottom center → export `.glb` (+Y up, apply modifiers) to `assets/models/props/`. Name materials `mat_wallpaper`/`mat_plywood` to get the game's textures automatically. Then add to `_dress()` / `_place_against()` in `maze.gd`. Credit every CC-BY asset in `CREDITS.md` (author, link, license) as you add it.

### Next models (priority order)

1. Rift: the lift frame and doors (from `another_level`), ~45 min
2. Real World studio dressing: audience cutouts, studio light rigs, camera on a tripod, the ON AIR mark, ~1 h
3. EXIT sign over the door (from `backrooms_vr`), ~20 min
4. Wall vents and plugs for the corridors, ~30 min
5. Reject variants (torn ear, "CANCELLED" sash, glowing eyes), ~30 min
6. A creepier Fan cutout, ~20 min

### Budgets (demo laptop, integrated graphics)

60 fps at 1080p, < 60k visible triangles, < 120 draw calls, one directional light, no shadows (`MatUtil.set_shadows_off`), textures ≤ 1024 px, download < 35 MB.

---

## 9. Voice lines

The real source is **`data/voice_lines.json`** (54 lines with IDs and captions). `RIGBOT_VOICE_SCRIPT.md` in the old folder describes the old design and is out of date. Teammate 2 should record from the JSON. Existing ID prefixes:

`cold_open`, `cold_open_solo`, `tape`, `tape_steal`, `combo`, `rig_reroute`, `rig_turntable`, `rig_trapdoors`, `rig_lights_out`, `rig_wet_floor`, `rig_size_swap`, `rig_swap`, `rig_commercial`, `act2`, `on_air`, `door_too_slow`, `door_dodge`, `overtime`, `caught`, `served`, `flattened`, `fan`, `flooded`, `escaped`, `time_up`, `cancelled`, `sponsor`, `attract`

**New for The Return:** `return_start` ("You're out! ...Wait, that's not my studio carpet."), `return_follow`, `return_glitch`, `return_pulled_back`, `return_leak`, `return_contested`, `return_claimed`, `rift_closed`. Two variants each, captions in the same style.

Missing audio files fall back to TV babble plus the caption, so recording can happen in any order.

---

## 10. Known issues

| Issue | Evidence | Fix |
|---|---|---|
| Popups draw on top of each other | `host_play_030.png`: "PINBALL" and "WIZARD" overlap | **Coded, not yet verified:** `Juice.popup()` now takes a `key`. A cat's combo popup replaces its previous one, and other popups that spawn within 2 m stack upward. Needs one autotest screenshot run. |
| ~~Not backed up online~~ | | **Done:** the inner `rigbot/.git` (2 commits) was moved to `Game\backups\rigbot_inner_git_2026-11-28`, and the whole project was committed and pushed from `game-jam` (commit `ed56fcf`). |
| Godot MCP connection points at the wrong project | `~/.kiro/settings/mcp.json` has `GODOT_PROJECT_PATH` = `Game\rigbot\new-game-project`, and the open editor is "New Game Project" | Point it at `godotgamejam\game-jam\rigbot` and open that project in the editor |
| Web build never tested on itch.io or the demo laptop | No upload yet | Section 11, step 2 |
| `maze.gd` header says 9 × 9 | `GRID` is 11 | Comment fix |
| `tools/fetch_polyhaven.py` mentions `tools/process_props.py` | The file doesn't exist | Process in Blender by hand, or write it |
| `CREDITS.md` doesn't list the new CC-BY downloads or sounds | | Add as each asset goes in |
| Meme cat faces are used as parody | `CREDITS.md` note | Keep the swap-for-drawn-versions fallback ready |

---

## 11. Implementation roadmap

Do these in order. Commit after every step. Upload to itch.io after every step that touches gameplay.

| # | Step | Time | Done when |
|---|---|---|---|
| 1 | ✅ **Git and GitHub:** one repo at `game-jam`, pushed to `abxn4r/game-jam`. `downloads/`, `reference/` and `screenshots/godot/` are ignored. | 15 min | Done Nov 28 |
| 2 | **First builds:** install the Godot 4.7.2 export templates (Editor → Manage Export Templates). Export Web (`build/web/index.html`, presets already in `export_presets.cfg`), zip the contents of `build/web/`, upload to itch.io as a draft, play Solo in Chrome on the demo laptop and note the fps. Export Windows (`build/windows/rigbot.exe`) and run Head-to-Head on **the two real laptops over the phone hotspot**; so far it's only been tested on localhost. | 1 h | A full Solo match runs in the browser at ≥ 50 fps (30 minimum), and a Head-to-Head match finishes on both laptops |
| 3 | **Fix the popup overlap.** Code done (section 10); verify with `tools\run_check.ps1 -Autotest`, then commit. | 20 min | No overlapping text in an autotest screenshot run |
| 4 | **Wire in the sounds** (section 7) as placeholders | 30 min | Scare has a real sting; Act 3 and overtime play the horror loop; eerie swell near Rejects |
| 5 | **The Return, rough version:** state, 3 × 2 studio, mark + hold, pull back when glitching, timeout. Solo only. | 2 h | You can win by holding the mark and the Intern can bounce you back |
| 6 | **The Return, complete:** leak, Rejects in the studio, bot goals, HUD ring and warnings, per-laptop lighting, network sync | 1.5–2 h | A Head-to-Head match ends in the studio on both laptops |
| 7 | **Models:** the lift as the rift, studio dressing, EXIT sign, vents and plugs. If option B or C is chosen (section 6), the outdoor scenery from `forest_tunnel-maze.glb` (+1–1.5 h). | 2.5 h | The studio reads as "real world" at a glance |
| 8 | **Voice:** add the Return lines to `voice_lines.json`; Teammate 2 records priority lines (`cold_open`, `caught`, `escaped`, `return_*`, `rig_*`) | 30 min (A) + recording (T2) | Rigbot talks in a real voice |
| 9 | **Playtest and tune** with other teams: Reject speed, rift timer, hold time, door break speed, scare timing, Head-to-Head fairness (wins per laptop) | Ongoing | Section 12 passes |
| 10 | **Polish menu**, only after 1–9, in order: Reject variants, creepier Fan, win streak ("winner stays"), title backdrop from `another_level`, applause meter, wrong-floor elevator, episode replay (Revision 3 section 11 ideas) | Pick in order | |
| 11 | **Submission prep:** licenses resolved (sounds, cat faces), `CREDITS.md`, README, itch.io page with "Contains mild jump scares", final web + Windows builds, tag `submission` | 1 h | Submitted on Podium |

**Gates:**
- **Gate 1 (end of Day 1):** steps 1–5 done; the web build with The Return (rough) is on itch.io.
- **Gate 2 (Day 2 midday):** steps 6–8 done; Head-to-Head with The Return works on both laptops.
- **Feature freeze (submission − 2 h):** tuning and bug fixes only.

**If time runs short, cut in this order:** step 10 → title backdrop → leak visuals (keep the Reject spawn) → bot behavior in Act 4 (the Intern just drives at the mark) → network sync of the claim ring (show the timer only). **Never cut:** the web build, The Return's rough version, the scares toggle.

---

## 12. Testing checklist

### Every upload

- [ ] Loads in under 15 s; title → match in 2 key presses.
- [ ] Full Solo match through to results; rematch without reloading.
- [ ] No errors in the Godot Output panel or the Chrome console.

### The Return

- [ ] Starts only when a 3-tape cat crosses the broken door line; the hard cap pauses.
- [ ] Holding the mark for 2.0 s wins; contested = no progress; progress kept while in the studio, reset on pull-back.
- [ ] A cat with < 3 tapes is pulled back after 4 s and lands in front of the door, never inside a wall.
- [ ] Stealing a tape in the studio flips who can claim.
- [ ] Rejects spawn from the rift at 6 s and every 8 s (max 2), and catch in the studio.
- [ ] Timeout at 25 s ends by tapes.
- [ ] Each laptop shows bright lighting when its own cat is in the studio.

### Before submission

- [ ] 60 fps on the demo laptop in the maze during lights out and in the studio.
- [ ] Head-to-Head: full match + rematch on both laptops over the phone hotspot; pulling laptop B off the hotspot → "connection lost" on B, A finishes; wins per laptop look even over 10+ matches.
- [ ] Scares toggle (S) turns off the Fan face and the stings; attract mode never scares.
- [ ] Scare stings are no louder than the loudest hit; no strobing.
- [ ] Every rig fires once and resets correctly; the maze is always connected.
- [ ] Works with Wi-Fi off (desktop) and in Chrome, Edge and Firefox (web).
- [ ] GitHub public, no secrets, no `reference/` folder; README and CREDITS complete; itch.io page public with the scare warning.

---

## 13. Table setup and pitch

- **Two laptops facing each other**, one player per laptop, Head-to-Head over a phone hotspot (set to Private, firewall allowed). If the network fails, both laptops run Solo.
- **Starting Head-to-Head:** run `rigbot.exe` on both. Laptop A: any key, then **H**. Laptop B: any key, then **J**; it finds the host by itself (LAN beacon on UDP 7778, game on UDP 7777). If the hotspot blocks broadcast, run B with `rigbot.exe -- --join=<A's IP>` (A shows its IP in the lobby). Allow the game through Windows Firewall on first run.
- If the client's own cat feels laggy on the hotspot, the fix is client-side prediction for the local cat (not built yet; only if playtests show it's needed).
- Yellow tablecloth, a WET FLOOR sign, the cardboard Rigbot head for the presenter, a borrowed speaker if possible.
- Sign: **RIGBOT: NOCLIP** · "Escape the Backrooms. Bounce back to reality. Only one of you makes it." · Controls (WASD/arrows, SPACE slam, SHIFT item) · "Contains mild jump scares".

**The pitch:** the full pitch and the 15-second spoken version are at the top of this file ("The pitch, in simple points"). The presenter should know the "15 seconds, out loud" line by heart.

---

## 14. Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Web build is slow or broken on the demo laptop | Medium | Step 2 today; lower `GRID` to 9, fewer dressing props, lower texture sizes |
| The Return takes longer than 4 h | Medium | Rough version first (2 h), cut list in section 11 |
| Head-to-Head fails on the venue hotspot | Medium | Tested with `tools/net_test.ps1`; Solo on both laptops as the fallback |
| Sound licenses can't be confirmed | High | Generic file names, CC0 replacements before submission |
| Meme faces or Backrooms assets get flagged | Low–medium | Credits, parody note, drawn-face fallback, Kane Pixels model never shipped |
| Two project copies drift | Medium | Only edit the git repo folder |
| Voice not recorded in time | Medium | Captions + TV babble already work |

---

## 15. What changed from Revision 2

| Revision 2 | Now |
|---|---|
| Rubber toys | Meme cats |
| Octagon room, 3 levels, intermissions | One shifting maze; acts by time and tapes |
| Aura points | Tapes (collect 3, steal by ramming) |
| Levels and rigs between levels | Rig Board rigs live, every 15–20 s |
| The Stagehand and the spotlight | Rejects (hunt the leader) and the Fan (moves when unseen) |
| The Last Door | The ON AIR door + **The Return** |
| RIGBOT.EXE boss | Not built (the model exists; possible later) |
| One-keyboard 2 Players | Removed; one player per keyboard |
| Table War (2 vs 2) | Dropped |
| Server and AI features | Dropped |

Carried over: wall bounce that speeds you up, SLAM, noclip/fall-and-return (now the Flooded Floor), Rigbot rigging against the leader, scares only for the caught player, the scares toggle, Head-to-Head netcode design, attract mode.

---

## 16. Open decisions

- [ ] **What the real world looks like:** A (TV studio, planned), B (outdoors from `forest_tunnel-maze.glb`) or C (both). Section 6.
- [ ] **Open world maps:** use them (and commit them), or leave them out?

- [ ] **The Return rules:** hold time (2.0 s), grace before being pulled back (4 s), length (25 s), whether the follower needs tapes to enter (proposed: no).
- [ ] **Git:** OK to delete the empty outer `game-jam/.git` and push `rigbot` to `abxn4r/game-jam`?
- [ ] **`original_backrooms.glb`:** use its pieces or not?
- [ ] **Sound licenses:** find the sources or replace with CC0?
- [ ] Event hours and submission deadline.
- [ ] Organizers OK with jump scares at the table.
