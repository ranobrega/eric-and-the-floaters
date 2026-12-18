# Eric and the Floaters — Godot 4 project

Runnable scaffold assembled from `docs/eric-and-the-floaters-godot-4-build-guide.md` (v1.4) and `docs/eric-and-the-floaters-spec.md` (v1.4). Placeholder ColorRect art, generated chiptune SFX.

## Run

1. Install Godot 4.7 (godotengine.org).
2. Open this folder as a project: `godot --path .` or File → Import → select `project.godot`.
3. Press F5 (or the play button). SPACE starts, WASD/arrows move, SPACE plants a bomb, ENTER restarts after GAME OVER. Gamepad: left stick + button A.

## Layout

```
res://
  project.godot     240x224 viewport, stretch canvas_items x4, nearest filter, input map, autoloads
  scenes/           main, player, floater, bomb, blast_tile
  scripts/          game.gd + sfx.gd (autoloads), main, hud, player, floater, bomb, blast_tile
  assets/sfx/       step_high, step_low, explosion, pop, death (.wav, ZX-style square/noise)
```

## Notes

- The board is a 2D array (`grid[y][x]`); no physics engine, all collisions are grid lookups.
- Title screen shows on boot; SPACE starts the run. High score persists in `user://eric.save`.
- Swap `make_rect` calls for 16x16 sprites when art lands — game logic never notices.
