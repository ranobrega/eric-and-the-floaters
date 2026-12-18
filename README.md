# Eric and the Floaters

A faithful single-screen remake of *Eric and the Floaters* (Hudson Soft, 1983 — the first
iteration of Bomberman) as a private, non-commercial learning project, built with **Godot 4.8**
and GDScript.

You play Eric, an archaeologist trapped in a randomized maze. Plant time bombs to blast
bricks and floaters, grab treasures, and reach the exit — which only opens once every
floater is dead. Don't get caught in your own blast.

## Contents

```
docs/   game design spec (v1.4) + Godot 4 build guide (v1.9) + original-game screenshots
game/   the runnable Godot project (scenes, scripts, generated chiptune SFX)
```

- Design spec: `docs/eric-and-the-floaters-spec.md`
- Step-by-step build guide (milestone roadmap M0–M6 with full GDScript): `docs/eric-and-the-floaters-godot-4-build-guide.md`

## Run the game

1. Install [Godot 4.8](https://godotengine.org) (4.7 also works).
2. Open `game/` as a project (`godot --path game`, or Import → `game/project.godot`).
3. Run in the project's own window (▶ dropdown → "Run Project in a New Window") or press F5.

The window is the native **240×224** screen at 1:1. To scale up on a big monitor, raise the
window override and stretch scale together by the same integer (e.g. 4× = 960×896 window +
`stretch/scale=4.0` in Project Settings).

## Controls

| Action | Keys |
|---|---|
| Move | WASD / arrow keys / left stick |
| Bomb | Space / gamepad button A |
| Start / restart | Space / Enter |

## How it works

- 15×13 grid of 16px cells; the board is a plain 2D array — no physics engine, all
  collisions are grid lookups.
- Bombs explode in a cross after a fuse; blasts chain-detonate other bombs, destroy one
  brick per arm, and kill Eric and floaters alike.
- Floaters have color moods (yellow → sky blue → pink → red); red ones hunt you. BONUS
  counts down per stage and is banked on stage clear — at zero, every floater turns red.
- Placeholder art (colored blocks) and generated square-wave SFX; swap in real 16×16
  sprites and jsfxr sounds when ready — the game logic never notices.

## License

[MIT](LICENSE) — see `LICENSE`. The game mechanics are not copyrightable; the name
"Bomberman" and its original art remain Hudson Soft/Konami IP, which is why this project
ships under its 1983-style name and with placeholder art. Private, non-commercial use.
