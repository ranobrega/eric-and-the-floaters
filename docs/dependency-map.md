# Eric and the Floaters — Dependency Map

Version: 2.0 (post-refactor)
Tracks: spec v1.4, build guide v1.9
Architecture: main.gd coordinator + 3 static helper classes (LevelBuilder, Combat, GameFlow)

---

## Entry Point

```
project.godot
  └── run/main_scene = "res://scenes/main.tscn"
        └── Main (Node2D) — script: main.gd
```

### Autoloads (initialized before main scene)

```
project.godot [autoload]
  ├── Game  → res://scripts/game.gd   (singleton: state, score, lives, high score)
  └── Sfx   → res://scripts/sfx.gd    (singleton: audio pool, sound effects)
```

---

## Scene Tree

```
Main (Node2D, main.gd)
├── Field (Node2D, position = (0, 16))          # shifts play field below HUD strip
│   ├── Board (Node2D)                           # wall & brick ColorRects (dynamic)
│   ├── Items (Node2D)                           # revealed treasure ColorRects (dynamic)
│   ├── Blasts (Node2D)                          # explosion BlastTile instances (dynamic)
│   └── Entities (Node2D)
│       ├── Player (instance of player.tscn)     # script: player.gd
│       ├── Bomb instances (dynamic)             # script: bomb.gd
│       └── Floater instances (dynamic)          # script: floater.gd
└── UI (CanvasLayer, hud.gd)
    ├── ScoreLabel (Label)
    ├── BonusLabel (Label)
    ├── StageLabel (Label)
    ├── EricsLabel (Label)
    ├── TitleLabel (Label)
    ├── BonusTableLabel (Label)
    ├── ControlsLabel (Label)
    ├── HighScoreLabel (Label)
    └── MessageLabel (Label)
```

---

## Script Dependency Graph (v2 — refactored)

```
┌─────────────────────────────────────────────────────────────────────┐
│                        AUTOLOADS                                    │
│  ┌──────────────┐         ┌──────────────┐                          │
│  │   game.gd    │         │   sfx.gd     │                          │
│  │  (Game)      │         │  (Sfx)       │                          │
│  │              │         │              │                          │
│  │ • COLS/ROWS  │         │ • step()     │                          │
│  │ • CELL/HUD   │         │ • explode()  │                          │
│  │ • level      │         │ • pop()      │                          │
│  │ • score      │         │ • die()      │                          │
│  │ • lives      │         │              │                          │
│  │ • high_score │         │ Preloads:    │                          │
│  │ • cell_center│         │ 5 .wav files │                          │
│  │ • cell_toplft│         │              │                          │
│  │ • reset_run()│         │              │                          │
│  │ • load/save  │         │              │                          │
│  │   _high_score│         │              │                          │
│  │ • time_scale │         │              │                          │
│  └──────┬───────┘         └──────┬───────┘                          │
│         │                        │                                  │
│         │  referenced by ALL     │  called by:                      │
│         │  scripts               │  player, main, helpers           │
│         ▼                        ▼                                  │
├─────────────────────────────────────────────────────────────────────┤
│                    STATIC HELPER CLASSES                            │
│                  (class_name + extends RefCounted)                  │
│                  All state lives in main.gd                         │
│                                                                     │
│  ┌────────────────────┐  ┌──────────────────┐  ┌─────────────────┐ │
│  │  LevelBuilder      │  │  Combat          │  │  GameFlow       │ │
│  │  level_builder.gd  │  │  combat.gd       │  │  game_flow.gd   │ │
│  │  (93 lines)        │  │  (80 lines)      │  │  (90 lines)     │ │
│  │                    │  │                  │  │                 │ │
│  │ static funcs:      │  │ static funcs:    │  │ static funcs:   │ │
│  │ • build_level(m)   │  │ • explode(m,o,p) │  │ • floater_died  │ │
│  │ • clear_board(m)   │  │ • blast_cells    │  │ • player_arrived│ │
│  │                    │  │ • add_blast_tile │  │ • on_player_died│ │
│  │ consts:            │  │ • remove_blast   │  │ • respawn_player│ │
│  │ • FILL_BASE/STEP   │  │ • destroy_brick  │  │ • game_over     │ │
│  │ • FILL_MAX         │  │ • reveal_hidden  │  │ • apply_item    │ │
│  │ • TREASURES_PER    │  │ • check_hazards  │  │ • level_cleared │ │
│  │                    │  │                  │  │                 │ │
│  │ preloads:          │  │ preloads:        │  │ references:     │ │
│  │ (none)             │  │ • blast_tile.tscn│  │ • LevelBuilder  │ │
│  │                    │  │                  │  │   .build_level()│ │
│  └─────────┬──────────┘  └────────┬─────────┘  └────────┬────────┘ │
│            │                      │                      │          │
│            └──────────────────────┼──────────────────────┘          │
│                                   ▼                                 │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │                     main.gd                                   │  │
│  │                   (Main node, 178 lines)                      │  │
│  │                                                               │  │
│  │  Owns ALL state: grid, bombs, blasts, items, buried,          │  │
│  │  exit_cell, exit_open, floaters_alive, state, bonus, etc.     │  │
│  │                                                               │  │
│  │  enum Kind { EMPTY, WALL, BRICK, EXIT }                       │  │
│  │  const PLAYER_SPAWN                                           │  │
│  │                                                               │  │
│  │  Grid helpers (called by helpers + entity scripts):           │  │
│  │    kind_at()  is_walkable()  is_blast()  has_bomb()           │  │
│  │    make_rect()  manhattan()  in_spawn_corner()                │  │
│  │                                                               │  │
│  │  Entity management:                                           │  │
│  │    register_bomb()  remove_bomb()                             │  │
│  │    spawn_floaters()  line_to_player()                         │  │
│  │    start_bonus()                                            │  │
│  │                                                               │  │
│  │  Title/flow:                                                  │  │
│  │    _ready()  show_title()  start_game()  _unhandled_input()   │  │
│  │                                                               │  │
│  │  Delegation wrappers (preserve external interface):           │  │
│  │    build_level()      → LevelBuilder.build_level(self)        │  │
│  │    explode()          → Combat.explode(self, ...)             │  │
│  │    remove_blast()     → Combat.remove_blast(self, ...)        │  │
│  │    floater_died()     → GameFlow.floater_died(self, ...)      │  │
│  │    player_arrived()   → GameFlow.player_arrived(self, ...)    │  │
│  │    _on_player_died()  → GameFlow.on_player_died(self)         │  │
│  └──────────────────────────────────────────────────────────────┘  │
│         │                    │                    │                 │
│         │ sets .main on      │ instantiates       │ polls via       │
│         ▼                    ▼                    ▼                 │
│  ┌─────────────┐      ┌─────────────┐      ┌─────────────┐         │
│  │ player.gd   │      │  bomb.gd    │      │  hud.gd     │         │
│  │ (Player)    │      │  (Bomb)     │      │  (UI)       │         │
│  └──────┬──────┘      └──────┬──────┘      └─────────────┘         │
│         │                    │                                      │
│         │ calls              │ calls                                │
│         ▼                    ▼                                      │
│  ┌─────────────┐      ┌─────────────┐                              │
│  │ floater.gd  │      │blast_tile.gd│                              │
│  │ (Floater)   │      │(BlastTile)  │                              │
│  └─────────────┘      └─────────────┘                              │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘

Helper cross-dependency:  GameFlow ──→ LevelBuilder (level_cleared → build_level)
No circular dependencies between class_name scripts.
```

---

## Per-Script Detail

### `game.gd` (autoload: `Game`)

**Depends on:** nothing (leaf node)

**Exports to all scripts:**
| Member | Type | Used By |
|--------|------|---------|
| `COLS`, `ROWS`, `CELL`, `HUD` | const int | main, player, floater, bomb, blast_tile, all helpers |
| `level` | var int | main, floater, hud, LevelBuilder, GameFlow |
| `score` | var int | main, hud, Combat, GameFlow |
| `lives` | var int | main, hud, GameFlow |
| `high_score` | var int | hud |
| `cell_center(c)` | func | player, floater, bomb, blast_tile, GameFlow |
| `cell_topleft(c)` | func | main (make_rect) |
| `reset_run()` | func | main |
| `load_high_score()` | func | game (internal), main (via reset_run) |
| `save_high_score()` | func | GameFlow (game_over) |
| `Engine.time_scale` | set in `_ready()` | global (0.5 = half speed) |

**File I/O:** `user://eric.save` (read on `_ready`/`reset_run`, write on `save_high_score`)

---

### `sfx.gd` (autoload: `Sfx`)

**Depends on:** 5 preloaded `.wav` files in `res://assets/sfx/`

**Exports to:** player.gd, main.gd, Combat, GameFlow

| Member | Type | Called By |
|--------|------|-----------|
| `step()` | func | player.gd `try_step()` |
| `explode()` | func | Combat `explode()` |
| `pop()` | func | GameFlow `floater_died()` |
| `die()` | func | GameFlow `on_player_died()` |

**Internal:** 8-channel `AudioStreamPlayer` pool, alternating step toggle

---

### `main.gd` (Main node — coordinator, 178 lines)

**Depends on:**
- `Game` (autoload) — constants, score, lives, level
- `Sfx` (autoload) — via helpers
- `LevelBuilder` (class_name) — `build_level()` wrapper
- `Combat` (class_name) — `explode()`, `remove_blast()` wrappers
- `GameFlow` (class_name) — `floater_died()`, `player_arrived()`, `_on_player_died()` wrappers
- `player.gd` — via `$Field/Entities/Player`
- `hud.gd` — via `$UI`

**Owns ALL game state:** `grid`, `bricks_gfx`, `buried`, `items`, `items_gfx`, `bombs`, `blasts`, `exit_cell`, `exit_open`, `exit_gfx`, `floaters_alive`, `state`, `bonus`, `bonus_timer`

**Group membership:** `add_to_group("main")` — queried by `hud.gd`

**Signals connected:**
- `player.died` → `_on_player_died()` → delegates to `GameFlow.on_player_died(self)`

**Public interface (called by entity scripts):**
| Method | Called By | Delegates To |
|--------|-----------|--------------|
| `kind_at(c)` | helpers, floater | — (native) |
| `is_walkable(c)` | player, floater, helpers | — (native) |
| `is_blast(c)` | player, floater, helpers | — (native) |
| `has_bomb(c)` | player, floater | — (native) |
| `make_rect(c, color)` | LevelBuilder, Combat | — (native) |
| `manhattan(a, b)` | LevelBuilder, main | — (native) |
| `in_spawn_corner(c)` | LevelBuilder | — (native) |
| `register_bomb(b)` | player.gd | — (native) |
| `remove_bomb(c)` | bomb.gd | — (native) |
| `spawn_floaters()` | LevelBuilder | — (native) |
| `line_to_player(from)` | floater.gd | — (native) |
| `start_bonus()` | LevelBuilder | — (native) |
| `build_level()` | main (internal) | → `LevelBuilder.build_level(self)` |
| `explode(origin, power)` | bomb.gd | → `Combat.explode(self, ...)` |
| `remove_blast(c)` | blast_tile.gd | → `Combat.remove_blast(self, c)` |
| `floater_died(f)` | floater.gd | → `GameFlow.floater_died(self, f)` |
| `player_arrived(c)` | player.gd | → `GameFlow.player_arrived(self, c)` |
| `_on_player_died()` | signal handler | → `GameFlow.on_player_died(self)` |

---

### `level_builder.gd` (`class_name LevelBuilder`, 93 lines)

**Type:** `extends RefCounted`, all methods `static`, takes `main: Node` as first parameter

**Depends on:**
- `Game` (autoload) — `ROWS`, `COLS`, `level`
- `main` (parameter) — reads/writes all board state, calls `main.kind_at()`, `main.make_rect()`, `main.manhattan()`, `main.in_spawn_corner()`, `main.spawn_floaters()`, `main.start_bonus()`

**Constants:** `FILL_BASE`, `FILL_STEP`, `FILL_MAX`, `TREASURES_PER_LEVEL`

**Static methods:**
| Method | Purpose |
|--------|---------|
| `build_level(main)` | Full level generation: walls, bricks, exit/treasure placement, board rendering, floater spawn, bonus start |
| `clear_board(main)` | Free all dynamic nodes, clear all dictionaries |

**Called by:** `main.build_level()` wrapper, `GameFlow.level_cleared()`

---

### `combat.gd` (`class_name Combat`, 80 lines)

**Type:** `extends RefCounted`, all methods `static`, takes `main: Node` as first parameter

**Depends on:**
- `Game` (autoload) — `score`
- `Sfx` (autoload) — `explode()`
- `main` (parameter) — reads/writes `grid`, `bombs`, `blasts`, `buried`, `items`, `bricks_gfx`, calls `main.kind_at()`, `main.make_rect()`, `main.is_blast()`
- `BlastTileScene` (preload) — `res://scenes/blast_tile.tscn`

**Static methods:**
| Method | Purpose |
|--------|---------|
| `explode(main, origin, power)` | Entry point: Sfx, blast_cells, add tiles, check hazards |
| `blast_cells(main, origin, power)` | Cross-pattern propagation, brick destruction, bomb chaining |
| `add_blast_tile(main, c)` | Instantiate BlastTile, register in main.blasts |
| `remove_blast(main, c)` | Remove from main.blasts |
| `destroy_brick(main, c)` | Clear grid cell, free gfx, +10 score, reveal hidden |
| `reveal_hidden(main, c)` | Exit → Kind.EXIT + gfx; treasure → items + gfx |
| `check_hazards(main)` | Kill player/floaters standing in blasts |

**Called by:** `main.explode()` wrapper, `main.remove_blast()` wrapper, `bomb.go_off()` (via main.explode)

---

### `game_flow.gd` (`class_name GameFlow`, 90 lines)

**Type:** `extends RefCounted`, all methods `static`, takes `main: Node` as first parameter

**Depends on:**
- `Game` (autoload) — `score`, `lives`, `level`, `cell_center()`, `save_high_score()`
- `Sfx` (autoload) — `pop()`, `die()`
- `LevelBuilder` (class_name) — `build_level()` called from `level_cleared()`
- `main` (parameter) — reads/writes `state`, `floaters_alive`, `exit_open`, `exit_gfx`, `bonus`, `items`, `items_gfx`, `player`, `ui`

**Static methods:**
| Method | Purpose | Async? |
|--------|---------|--------|
| `floater_died(main, f)` | Score, sfx, free floater, unlock exit if last | No |
| `player_arrived(main, c)` | Item pickup, blast death, exit check | No |
| `on_player_died(main)` | Death sequence: sfx, lives-1, wait, respawn/game_over | Yes (`await`) |
| `respawn_player(main)` | Reset position, invincibility flash | Yes (`await`) |
| `game_over(main)` | Save high score, show message | No |
| `apply_item(main, what, c)` | +500 score, stat upgrade (capped) | No |
| `level_cleared(main)` | Bank bonus, reset power-ups, next level | Yes (`await`) |

**Called by:** `main.floater_died()` wrapper, `main.player_arrived()` wrapper, `main._on_player_died()` wrapper

**Cross-helper dependency:** `GameFlow.level_cleared()` → `LevelBuilder.build_level(main)`

---

### `player.gd` (Player node)

**Depends on:**
- `Game` (autoload) — `CELL`, `ROWS`, `cell_center()`
- `Sfx` (autoload) — `step()`
- `main` (set by main.gd) — `state`, `is_walkable()`, `has_bomb()`, `register_bomb()`, `player_arrived()` (wrapper → GameFlow)
- `bomb.tscn` — preloaded inline in `drop_bomb()`

**Group membership:** `add_to_group("player")` — queried by `Combat.check_hazards()` and `floater.gd`

**Signals emitted:**
- `died` → connected to `main.gd::_on_player_died()` → `GameFlow.on_player_died()`

**Unchanged by refactor.**

---

### `floater.gd` (Floater node, dynamic)

**Depends on:**
- `Game` (autoload) — `CELL`, `level`, `cell_center()`
- `main` (set by main.gd) — `state`, `is_walkable()`, `has_bomb()`, `line_to_player()`, `is_blast()`, `floater_died()` (wrapper → GameFlow)
- `player` — via `get_tree().get_first_node_in_group("player")`

**Group membership:** `add_to_group("floaters")` — queried by `Combat.check_hazards()` and `main.start_bonus()`

**Unchanged by refactor.**

---

### `bomb.gd` (Bomb node, dynamic)

**Depends on:**
- `Game` (autoload) — `cell_center()`
- `main` (set by main.gd) — `remove_bomb()`, `explode()` (wrapper → Combat)
- `placer` (set by player.gd) — reads/writes `.bombs_alive`

**Unchanged by refactor.**

---

### `blast_tile.gd` (BlastTile node, dynamic)

**Depends on:**
- `Game` (autoload) — `cell_center()`
- `main` (set by Combat.add_blast_tile) — `remove_blast()` (wrapper → Combat)

**Unchanged by refactor.**

---

### `hud.gd` (UI CanvasLayer)

**Depends on:**
- `Game` (autoload) — `score`, `level`, `lives`, `high_score`
- `main` — via `get_tree().get_first_node_in_group("main")`, reads `.bonus`

**Unchanged by refactor.**

---

## Data Flow Diagram (v2)

```
INPUT
  │
  ├── Keyboard/Gamepad ──→ project.godot InputMap ──→ Input singleton
  │                                              │
  │                         ┌────────────────────┼────────────────────┐
  │                         ▼                    ▼                    ▼
  │                   player.gd            main.gd              (ui_accept)
  │                   _physics_process     _unhandled_input     title→start
  │                   read_input()         start_game()          over→restart
  │                   try_step()           build_level() ──→ LevelBuilder
  │                   drop_bomb()               │
  │                         │                    ▼
  │                         ▼              spawn_floaters()
  │                   main.is_walkable()   start_bonus()
  │                   main.has_bomb()
  │                         │
  └─────────────────────────┼──────────────────────────────────┐
                            ▼                                  │
                      GAME STATE (main.gd)                     │
                      ┌─────────────────────┐                  │
                      │ grid[y][x]          │                  │
                      │ bombs{}             │                  │
                      │ blasts{}            │                  │
                      │ items{}             │                  │
                      │ buried{}            │                  │
                      │ state, bonus        │                  │
                      └──────────┬──────────┘                  │
                                 │                             │
              ┌──────────────────┼──────────────────┐          │
              ▼                  ▼                  ▼          │
         player.gd          floater.gd          bomb.gd        │
         _physics_process   _physics_process    Timer→go_off() │
              │                  │                  │          │
              ▼                  ▼                  ▼          │
         main.player_       main.floater_      main.explode() ─┼──→ Combat.explode()
         arrived() ─────────┼──→ GameFlow.      │              │     ├─ blast_cells()
              │              │   player_arrived()│              │     ├─ add_blast_tile()
              ▼              ▼                  ▼              │     └─ check_hazards()
         GameFlow.      GameFlow.          Combat.              │            │
         apply_item()   floater_died()     blast_cells() ───────┘            ▼
         level_cleared()                        │                    player.death()
              │                                 ├── destroy_brick()   floater.destroy()
              ▼                                 └── chain() ──→ bomb.go_off()
         LevelBuilder.build_level()                                      │
                                                                          ▼
                                                                   GameFlow.floater_died()
```

---

## Call Graph: Key Flows (v2)

### Game Start (Title → Playing)
```
main._unhandled_input(ui_accept)
  └── main.start_game()
        ├── ui.hide() × 4 labels
        └── main.build_level() ──→ LevelBuilder.build_level(self)
              ├── LevelBuilder.clear_board(main)
              ├── grid generation (walls, bricks)
              ├── exit + treasure placement
              ├── board rendering (main.make_rect)
              ├── main.spawn_floaters()
              │     └── FloaterScene.instantiate() × N
              │           └── floater._ready()
              ├── main.start_bonus()
              └── main.state = "playing"
```

### Bomb Drop → Explosion → Chain Reaction
```
player._physics_process
  └── Input.is_action_just_pressed("drop_bomb")
        └── player.drop_bomb()
              ├── bombs_alive += 1
              ├── bomb.tscn.instantiate()
              └── main.register_bomb(b)
                    ├── bombs[b.cell] = b
                    └── entities.add_child(b)
                          └── bomb._ready()
                                └── Timer(FUSE=2.2s) → bomb.go_off()
                                      ├── main.remove_bomb(cell)
                                      ├── main.explode(cell, power) ──→ Combat.explode(self, ...)
                                      │     ├── Sfx.explode()
                                      │     ├── Combat.blast_cells(main, origin, power)
                                      │     │     ├── Combat.destroy_brick(main, p)
                                      │     │     │     ├── Game.score += 10
                                      │     │     │     └── Combat.reveal_hidden(main, c)
                                      │     │     └── main.bombs[p].chain() → go_off() (recursion)
                                      │     ├── Combat.add_blast_tile(main, c) per cell
                                      │     └── Combat.check_hazards(main)
                                      │           ├── player.death() if in blast
                                      │           └── floater.destroy() ──→ main.floater_died()
                                      │                                        ──→ GameFlow.floater_died()
                                      ├── placer.bombs_alive -= 1
                                      └── queue_free()
```

### Player Death → Respawn / Game Over
```
[floater.gd _physics_process: pixel overlap]
  └── player.death()
        └── died.emit()
              └── main._on_player_died() ──→ GameFlow.on_player_died(self)
                    ├── Sfx.die()
                    ├── main.state = "dying"
                    ├── Game.lives -= 1
                    ├── await main.get_tree().create_timer(1.0).timeout
                    ├── if lives <= 0:
                    │     └── GameFlow.game_over(main)
                    │           ├── main.state = "over"
                    │           ├── Game.save_high_score()
                    │           └── show "GAME OVER" MessageLabel
                    └── else:
                          └── GameFlow.respawn_player(main)
                                ├── reset position to SPAWN
                                ├── invincible = true
                                ├── flashing tween (2s)
                                ├── invincible = false
                                └── main.state = "playing"
```

### Stage Clear → Next Level
```
player._on_arrived()
  └── main.player_arrived(cell) ──→ GameFlow.player_arrived(self, cell)
        ├── if items.has(c): GameFlow.apply_item(main, ...)
        ├── if main.is_blast(c): main.player.death()
        └── elif c == exit_cell and exit_open:
              └── GameFlow.level_cleared(main)
                    ├── main.state = "clear"
                    ├── Game.score += main.bonus
                    ├── show "STAGE CLEAR"
                    ├── await 1.0s
                    ├── Game.level += 1
                    ├── reset player position
                    ├── player.bombs_alive = 0
                    └── LevelBuilder.build_level(main)  (next stage)
```

### Floater AI Decision (per cell arrival)
```
floater._physics_process
  ├── contact death check (pixel distance < CELL * 0.75)
  │     └── player.death()
  ├── if moving: return
  ├── choose_direction()
  │     ├── build options[] (main.is_walkable, main.has_bomb)
  │     ├── if mood == 3 (red):
  │     │     └── main.line_to_player() → chase if visible
  │     ├── momentum: 55% keep facing
  │     ├── chase_chance: main.line_to_player() → hunt
  │     └── random: options.pick_random()
  └── try_step(facing)
        ├── cell += dir
        ├── tween position (move_time)
        └── _arrived()
              ├── moving = false
              └── if main.is_blast(cell): destroy()
                    └── main.floater_died(self) ──→ GameFlow.floater_died(self, f)
                          ├── main.floaters_alive -= 1
                          ├── Game.score += f.points()
                          ├── Sfx.pop()
                          ├── f.queue_free()
                          └── if floaters_alive <= 0: main.exit_open = true
```

---

## External Dependencies

| Dependency | Type | Used By |
|------------|------|---------|
| `res://assets/sfx/step_high.wav` | Audio file | sfx.gd (preload) |
| `res://assets/sfx/step_low.wav` | Audio file | sfx.gd (preload) |
| `res://assets/sfx/explosion.wav` | Audio file | sfx.gd (preload) |
| `res://assets/sfx/pop.wav` | Audio file | sfx.gd (preload) |
| `res://assets/sfx/death.wav` | Audio file | sfx.gd (preload) |
| `user://eric.save` | Save file | game.gd (read/write) |
| `res://scenes/bomb.tscn` | PackedScene | main.gd, player.gd (preload) |
| `res://scenes/blast_tile.tscn` | PackedScene | combat.gd (preload) |
| `res://scenes/floater.tscn` | PackedScene | main.gd (preload) |
| `res://scenes/player.tscn` | PackedScene | main.tscn (instance) |

---

## Refactoring Notes (v1 → v2)

### What changed

| Aspect | v1 (monolithic) | v2 (refactored) |
|--------|----------------|-----------------|
| `main.gd` size | 394 lines | 178 lines |
| Total scripts | 8 | 11 (3 new helpers) |
| Level generation | Inside `main.gd` | `LevelBuilder` static class |
| Blast/combat logic | Inside `main.gd` | `Combat` static class |
| Death/progression | Inside `main.gd` | `GameFlow` static class |
| State ownership | `main.gd` | `main.gd` (unchanged) |
| External interface | Direct methods | Same methods, now delegation wrappers |
| Other scripts | — | Zero changes needed |

### Design decisions

1. **Static methods over instances**: Helpers are stateless — all state lives in `main.gd`. Static methods with `main` as first parameter avoid instantiation overhead and lifecycle management.

2. **`class_name` over preload**: Global class registration avoids circular preload issues. `GameFlow` → `LevelBuilder` cross-reference works because `class_name` types are resolved globally at parse time.

3. **Wrapper pattern**: `main.gd` preserves its public interface via thin delegation wrappers. Entity scripts (`player.gd`, `floater.gd`, `bomb.gd`, `blast_tile.gd`) require zero changes.

4. **Type inference fix**: `:=` cannot infer types from `main.method()` calls when `main` is typed as `Node`. Explicit type annotations (e.g., `var k: int = main.kind_at(p)`) are required in helper classes.

5. **No circular dependencies**: `GameFlow` → `LevelBuilder` is one-directional. `LevelBuilder` and `Combat` only call back to `main` (parameter), never to each other.

---

## Summary Statistics (v2)

| Metric | v1 | v2 |
|--------|-----|-----|
| Scripts | 8 | 11 |
| Scenes | 5 | 5 |
| Autoloads | 2 | 2 |
| Audio assets | 5 | 5 |
| `main.gd` lines | 394 | 178 |
| Largest file | main.gd (394) | main.gd (178) |
| Static helper classes | 0 | 3 |
| Group registrations | 3 | 3 |
| External file dependencies | 11 | 11 |
| Files changed in refactor | — | 4 (main.gd + 3 new) |
| Files unchanged in refactor | — | 7 (player, floater, bomb, blast_tile, hud, game, sfx) |
