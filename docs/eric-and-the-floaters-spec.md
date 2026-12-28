# Eric and the Floaters - Game Design Spec

Version: 1.5 (December 28, 2026)
Project: Eric and the Floaters, a Bomberman-clone pet project built with Godot 4. Goals: learning game development, private non-commercial use.
Companion document: "Eric and the Floaters - Godot 4 Build Guide" (implementation, GDScript reference code, milestones).

## 1. Overview

A faithful single-screen remake of Eric and the Floaters (Hudson Soft, 1983; ZX Spectrum edition published by Sinclair Research, 1984), the first iteration of Bomberman. The player controls Eric, an archaeologist trapped in a randomized maze, using time bombs to destroy floaters and walls, finding treasures and the stage exit.

## 2. Core rules

- 2D grid, 15 x 13 cells, 16 px per cell. Eric moves cell by cell in four directions.
- Two wall types: indestructible walls (border plus the every-other-cell pillar pattern) and destructible bricks.
- Bombs explode after a short fuse, blasting a cross pattern. The blast destroys bricks, kills Eric and kills floaters, and detonates other bombs (chain reactions).
- Destroyed bricks can reveal treasure or the level exit.
- Blast arms stop at walls; each arm destroys exactly one brick; blast reaching a bomb triggers it early.
- All floaters dead unlocks the exit. Stepping on the exit clears the stage.
- Eric dies if touched by a floater, or caught in an explosion, including his own. Touched means pixel overlap, including mid-move pass-throughs, faithful to 1983. Losing all ERICS ends the run.
- Levels are generated randomly. Difficulty scales per stage: more floaters and denser brick fill.

## 3. Controls

- Move: arrow keys or WASD. In the future, the game shall be playable using a game controller.
- Bomb: SPACE.
- Original 1983 scheme (for reference): W/A/D/X or I/J/L/M, SPACE for bomb.

## 4. HUD

Layout per the original screenshots:

- SCORE: total score, six digits.
- BONUS: per-stage countdown, starts at 1000, ticks down during play. Remaining BONUS is banked on stage clear.
- STAGE: current stage number.
- ERICS: remaining lives.
- Title screen: game title "Eric and The Floaters", BONUS POINTS table, controls list, SCORE and HIGH SCORE, "PRESS SPACE KEY TO START GAME".

## 5. Floaters

- Floaters wander the maze. At each cell they commit to a direction: momentum first, then mood-dependent hunting, then random.
- Floaters have color moods with no faces (ZX style): yellow (calm), sky blue (transitioning), pink (worried), red (hunting).
- Mood escalates over time on a random timer. Red floaters chase Eric on line of sight and move faster.
- Kill points by mood: yellow 30, sky blue 80, pink 130, red 180. Luring a red floater into a bomb is a deliberate tactic: risk pays.

## 6. Scoring

- Brick destroyed: 10 points.
- Floater destroyed: 30 to 180 by mood.
- Treasure picked up: 500 points.
- Stage clear: remaining BONUS banked.
- BONUS reaching zero: every live floater escalates to red mood.

## 7. Treasures and exit

- Four bricks per stage hide one treasure each, one of every type: +1 bomb, +1 blast power, +1 speed, +1 life.
- A treasure collected at its cap still pays its 500 points; only the stat is wasted.
- Total bombs per stage: 3
- Total blast power per stage: 5
- Total speed per stage: 3
- Total lives in a run: 5
- Bomb, blast power and speed reset at each stage clear: Eric starts every stage with one bomb, minimum blast radius and base speed. Extra ERICS carry over between stages.
- The exit hides under the brick farthest from the spawn; it is inert until all floaters are dead.

## 8. Difficulty scaling

- Brick fill: 40 percent on stage 1, +3 points of fill per stage, capped at 75 percent.
- Floaters: 2 on stage 1, +1 every two stages, capped at 8. Spawn at least 8 cells from Eric.
- Floater speed increases slightly per stage; mood escalation gets faster on later stages.

## 9. Life and game flow

- A run starts with 3 ERICS. On death: 1 second settle, respawn at spawn corner with 2 seconds of invincibility (flashing). Stage layout unchanged.
- At 0 ERICS: GAME OVER, press Enter to restart the run from stage 1. Check if a HIGH SCORE was achieved, store and show on the Title screen.
- ERICS reset between runs; bomb, power and speed already reset at each stage clear (see §2).

## 10. Sound

- Eric's movement plays a two-note step effect: a short blip per step, alternating high and low (high, low, high, low, and so on).
- No step sound while Eric is idle or blocked against a wall.
- A bomb explosion plays an explosion sound, once per bomb, chained bombs included.
- A floater killed by a blast plays a pop.
- Eric's death plays a distinct death sound.
- There is no background music, in gameplay or on menus.
- All sounds mimic 8-bit platform audio, ZX Spectrum style: short, square-wave flavored, lo-fi. Generate with jsfxr/sfxr; .wav files under assets/sfx. The step metronome is the game's only rhythm.

## 11. Technical constraints

- Engine: Godot 4.7, GDScript.
- Viewport 240 x 224 (15 x 13 cells plus 16 px HUD strip), pixel-perfect integer scaling, nearest-neighbor filtering.
- Data-first architecture: the board is a 2D array of cell kinds; all collisions are grid lookups, no physics engine.
- Art: placeholder rectangles first, 16 px pixel art later, faceless floaters, ZX Spectrum-flavored palette when in doubt.

## 12. Screens

**Title Screen**

![Image](./screens/main-menu.png "menu")

**Eric and Two Floaters**

![Image](./screens/eric-and-two-floaters.png)

**Explosion Example**

![Image](./screens/explosion-example.png)

**Eric and a Treasure**

![Image](./screens/eric-and-a-treasure.png)

**Eric and the Exit**

![Image](./screens/eric-and-the-exit.png)

## 13. Reference material

- Historical sources consulted November 2026: Wikipedia (Bomberman, 1983 video game), Bomberpedia, Spectrum Computing entry 1639.

## Changelog

- v1.0, November 25, 2026: initial spec. Rules, HUD vocabulary, floater moods, BONUS counter, difficulty and scoring fixed against original-game screenshots and documented history.
- v1.1, December 8, 2026: refined, added the screenshots.
- v1.2, December 8, 2026: review pass. Section 7 corrected to four treasure bricks (one of each type) plus the capped-treasure rule; contact death made explicit (pixel overlap, mid-move pass-through). Build guide aligned as v1.1.
- v1.3, December 9, 2026: added section 10 (Sound). Two-note alternating step effect while Eric moves, silence while idle, no background music anywhere. Remaining effects pending.
- v1.4, December 9, 2026: completed section 10 (Sound). Explosion, floater pop and Eric death sounds specified; all sounds constrained to 8-bit ZX Spectrum style. Sound list complete. Build guide aligned as v1.3.
