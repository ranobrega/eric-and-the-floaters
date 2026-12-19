# Eric and the Floaters — Dependency Map

Version: 1.0
Tracks: spec v1.4, build guide v1.9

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
    └── MessageLabel (Label, hidden by default)
```

---

## Script Dependency Graph

```
┌─────────────────────────────────────────────────────────────────┐
│                        AUTOLOADS                                │
│  ┌──────────────┐         ┌──────────────┐                     │
│  │   game.gd    │         │   sfx.gd     │                     │
│  │  (Game)      │         │  (Sfx)       │                     │
│  │              │         │              │                     │
│  │ • COLS/ROWS  │         │ • _play()    │                     │
│  │ • CELL/HUD   │         │ • step()     │                     │
│  │ • level      │         │ • explode()  │                     │
│  │ • score      │         │ • pop()      │                     │
│  │ • lives      │         │ • die()      │                     │
│  │ • high_score │         │              │                     │
│  │ • cell_center│         │ Preloads:    │                     │
│  │ • cell_toplft│         │ 5 .wav files │                     │
│  │ • reset_run()│         │              │                     │
│  │ • load/save  │         │              │                     │
│  │   _high_score│         │              │                     │
│  └──────┬───────┘         └──────┬───────┘                     │
│         │                        │                             │
│         │  referenced by ALL     │  called by:                 │
│         │  other scripts         │  player.gd, main.gd         │
│         ▼                        ▼                             │
├─────────────────────────────────────────────────────────────────┤
│                      SCENE SCRIPTS                              │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                     main.gd                               │  │
│  │                   (Main node)                             │  │
│  │                                                           │  │
│  │  Depends on:  Game (autoload), Sfx (autoload)            │  │
│  │  References:  player, bomb.gd, floater.gd,               │  │
│  │               blast_tile.gd, hud.gd (via $UI)            │  │
│  │                                                           │  │
│  │  Preloads:                                            │  │
│  │    • bomb.tscn → BombScene                              │  │
│  │    • blast_tile.tscn → BlastTileScene                   │  │
│  │    • floater.tscn → FloaterScene                        │  │
│  │                                                           │  │
│  │  Functions (grouped by responsibility):                 │  │
│  │                                                           │  │
│  │  ┌─ Lifecycle ──────────────────────────────────────┐   │  │
│  │  │ _ready()          → add_to_group, wire player,   │   │  │
│  │  │                     show_title()                  │   │  │
│  │  │ show_title()      → set state="title", show UI   │   │  │
│  │  │ start_game()      → hide title UI, build_level() │   │  │
│  │  │ _unhandled_input()→ ui_accept: title→start,      │   │  │
│  │  │                     over→restart                  │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ Grid Helpers ────────────────────────────────────┐   │  │
│  │  │ kind_at(c)       → grid lookup, WALL if out of   │   │  │
│  │  │                     bounds                         │   │  │
│  │  │ is_walkable(c)   → EMPTY or EXIT                  │   │  │
│  │  │ is_blast(c)      → blasts.has(c)                  │   │  │
│  │  │ has_bomb(c)      → bombs.has(c)                   │   │  │
│  │  │ make_rect(c,col) → ColorRect factory              │   │  │
│  │  │ manhattan(a,b)   → distance metric                │   │  │
│  │  │ in_spawn_corner(c)→ manhattan <= 1 from spawn     │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ Level Generation ────────────────────────────────┐   │  │
│  │  │ build_level()     → clear_board(), gen walls,     │   │  │
│  │  │                     gen bricks, hide exit+treasure│   │  │
│  │  │                     draw board, spawn_floaters(), │   │  │
│  │  │                     start_bonus()                  │   │  │
│  │  │ clear_board()     → free all dynamic nodes,       │   │  │
│  │  │                     clear dictionaries             │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ Bombs & Blasts ──────────────────────────────────┐   │  │
│  │  │ register_bomb(b)  → bombs[cell]=b, add to tree    │   │  │
│  │  │ remove_bomb(c)    → bombs.erase(c)                │   │  │
│  │  │ explode(origin,p) → Sfx.explode(), blast_cells(), │   │  │
│  │  │                     add_blast_tile() × N,          │   │  │
│  │  │                     check_hazards()                │   │  │
│  │  │ blast_cells(o,p)  → cross pattern, destroy_brick(),│   │  │
│  │  │                     chain() other bombs            │   │  │
│  │  │ add_blast_tile(c) → instantiate BlastTileScene    │   │  │
│  │  │ remove_blast(c)   → blasts.erase(c)               │   │  │
│  │  │ destroy_brick(c)  → grid=EMPTY, +10 score,        │   │  │
│  │  │                     reveal_hidden()                │   │  │
│  │  │ reveal_hidden(c)  → exit→Kind.EXIT + gfx,         │   │  │
│  │  │                     treasure→items[c] + gfx        │   │  │
│  │  │ check_hazards()   → player.death() if in blast,   │   │  │
│  │  │                     floater.destroy() if in blast  │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ Floaters & Death ────────────────────────────────┐   │  │
│  │  │ spawn_floaters()  → count/speed/chance by level,  │   │  │
│  │  │                     instantiate FloaterScene       │   │  │
│  │  │ line_to_player(f) → LOS check, returns direction  │   │  │
│  │  │ floater_died(f)   → -1 alive, +points, Sfx.pop(), │   │  │
│  │  │                     open exit if last one          │   │  │
│  │  │ player_arrived(c) → apply_item(), blast death,    │   │  │
│  │  │                     exit→level_cleared()           │   │  │
│  │  │ _on_player_died() → Sfx.die(), -1 life, await 1s, │   │  │
│  │  │                     respawn or game_over()         │   │  │
│  │  │ respawn_player()  → reset pos, invincible flash   │   │  │
│  │  │ game_over()       → state="over", save_high_score│   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ Items & Progression ─────────────────────────────┐   │  │
│  │  │ apply_item(what,c)→ +500 score, stat upgrade      │   │  │
│  │  │                     (capped: 3/5/3/5)              │   │  │
│  │  │ level_cleared()   → +bonus score, await 1s,       │   │  │
│  │  │                     level+1, build_level()         │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ BONUS Stopwatch ─────────────────────────────────┐   │  │
│  │  │ start_bonus()     → free old timer, bonus=1000,   │   │  │
│  │  │                     0.25s tick, at 0→force_red()  │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  └───────────────────────────────────────────────────────────┘  │
│         │                    │                    │              │
│         │ sets .main on      │ instantiates       │ polls via    │
│         ▼                    ▼                    ▼              │
│  ┌─────────────┐      ┌─────────────┐      ┌─────────────┐      │
│  │ player.gd   │      │  bomb.gd    │      │  hud.gd     │      │
│  │ (Player)    │      │  (Bomb)     │      │  (UI)       │      │
│  └──────┬──────┘      └──────┬──────┘      └─────────────┘      │
│         │                    │                                   │
│         │ calls              │ calls                             │
│         ▼                    ▼                                   │
│  ┌─────────────┐      ┌─────────────┐                           │
│  │ floater.gd  │      │blast_tile.gd│                           │
│  │ (Floater)   │      │(BlastTile)  │                           │
│  └─────────────┘      └─────────────┘                           │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

---

## Per-Script Detail

### `game.gd` (autoload: `Game`)

**Depends on:** nothing (leaf node)

**Exports to all scripts:**
| Member | Type | Used By |
|--------|------|---------|
| `COLS`, `ROWS`, `CELL`, `HUD` | const int | main, player, floater, bomb, blast_tile |
| `level` | var int | main, floater, hud |
| `score` | var int | main, hud |
| `lives` | var int | main, hud |
| `high_score` | var int | hud |
| `cell_center(c)` | func | player, floater, bomb, blast_tile, main |
| `cell_topleft(c)` | func | main |
| `reset_run()` | func | main |
| `load_high_score()` | func | game (internal), main (via reset_run) |
| `save_high_score()` | func | main |

**File I/O:** `user://eric.save` (read on `_ready`/`reset_run`, write on `save_high_score`)

---

### `sfx.gd` (autoload: `Sfx`)

**Depends on:** 5 preloaded `.wav` files in `res://assets/sfx/`

**Exports to:** player.gd, main.gd

| Member | Type | Called By |
|--------|------|-----------|
| `step()` | func | player.gd `try_step()` |
| `explode()` | func | main.gd `explode()` |
| `pop()` | func | main.gd `floater_died()` |
| `die()` | func | main.gd `_on_player_died()` |

**Internal:** 8-channel `AudioStreamPlayer` pool, alternating step toggle

---

### `main.gd` (Main node)

**Depends on:**
- `Game` (autoload) — constants, score, lives, level
- `Sfx` (autoload) — explode, pop, die
- `player.gd` — via `$Field/Entities/Player`, calls `player.death()`, reads `player.cell`, sets `player.main`
- `bomb.gd` — via `BombScene` preload, calls `bomb.chain()`, sets `bomb.main`
- `floater.gd` — via `FloaterScene` preload, calls `floater.destroy()`, `floater.force_red()`, `floater.points()`, sets `floater.main`
- `blast_tile.gd` — via `BlastTileScene` preload, sets `bt.main`
- `hud.gd` — via `$UI` (CanvasLayer with hud.gd attached)

**Group membership:** `add_to_group("main")` — queried by `hud.gd` and `floater.gd`

**Signals connected:**
- `player.died` → `_on_player_died()`

**Signals emitted:** none

**State machine:** `"title"` → `"playing"` → `"dying"` → `"playing"` / `"over"` / `"clear"` → `"playing"`

---

### `player.gd` (Player node)

**Depends on:**
- `Game` (autoload) — `CELL`, `ROWS`, `cell_center()`
- `Sfx` (autoload) — `step()`
- `main` (set by main.gd) — `state`, `is_walkable()`, `has_bomb()`, `register_bomb()`, `player_arrived()`
- `bomb.tscn` — preloaded inline in `drop_bomb()`

**Group membership:** `add_to_group("player")` — queried by `main.gd` `check_hazards()` and `floater.gd` `_physics_process()`

**Signals emitted:**
- `died` → connected to `main.gd::_on_player_died()`

**Called by:**
- `main.gd` — sets `.main`, connects `died`, calls `death()`, `show()`, reads `.cell`, `.SPAWN`, `.bombs_alive`, `.max_bombs`, `.power`, `.speed_level`, `.invincible`, `.position`
- `floater.gd` — calls `death()` on pixel overlap

---

### `floater.gd` (Floater node, dynamic)

**Depends on:**
- `Game` (autoload) — `CELL`, `level`, `cell_center()`
- `main` (set by main.gd) — `state`, `is_walkable()`, `has_bomb()`, `line_to_player()`, `is_blast()`, `floater_died()`
- `player` — via `get_tree().get_first_node_in_group("player")`, reads `.position`, calls `.death()`

**Group membership:** `add_to_group("floaters")` — queried by `main.gd` `check_hazards()` and bonus timer

**Called by:**
- `main.gd` — sets `.cell`, `.move_time`, `.chase_chance`, `.main`; calls `destroy()`, `force_red()`, `points()`

---

### `bomb.gd` (Bomb node, dynamic)

**Depends on:**
- `Game` (autoload) — `cell_center()`
- `main` (set by main.gd) — `remove_bomb()`, `explode()`
- `placer` (set by player.gd) — reads/writes `.bombs_alive`

**Called by:**
- `player.gd` — sets `.cell`, `.power`, `.placer`; calls via `main.register_bomb()`
- `main.gd` — calls `chain()` during blast propagation

---

### `blast_tile.gd` (BlastTile node, dynamic)

**Depends on:**
- `Game` (autoload) — `cell_center()`
- `main` (set by main.gd) — `remove_blast()`

**Called by:**
- `main.gd` — sets `.cell`, `.main`; instantiated via `BlastTileScene`

---

### `hud.gd` (UI CanvasLayer)

**Depends on:**
- `Game` (autoload) — `score`, `level`, `lives`, `high_score`
- `main` — via `get_tree().get_first_node_in_group("main")`, reads `.bonus`

**Child nodes accessed:** `$ScoreLabel`, `$BonusLabel`, `$StageLabel`, `$EricsLabel`, `$HighScoreLabel`

**Called by:** nothing (polls in `_process()`)

---

## Data Flow Diagram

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
  │                   try_step()           build_level()
  │                   drop_bomb()
  │                         │                    │
  │                         ▼                    ▼
  │                   main.is_walkable()   spawn_floaters()
  │                   main.has_bomb()      start_bonus()
  │                         │                    │
  └─────────────────────────┼────────────────────┘
                            ▼
                      GAME STATE (main.gd)
                      ┌─────────────────────┐
                      │ grid[y][x]          │
                      │ bombs{}             │
                      │ blasts{}            │
                      │ items{}             │
                      │ buried{}            │
                      │ state, bonus        │
                      └──────────┬──────────┘
                                 │
              ┌──────────────────┼──────────────────┐
              ▼                  ▼                  ▼
         player.gd          floater.gd          bomb.gd
         _physics_process   _physics_process    Timer→go_off()
              │                  │                  │
              ▼                  ▼                  ▼
         main.player_       main.floater_      main.explode()
         arrived()          died()             ├─ blast_cells()
              │                  │             ├─ add_blast_tile()
              ▼                  ▼             └─ check_hazards()
         apply_item()       exit_open=true          │
         level_cleared()                         ▼
                                          player.death()
                                          floater.destroy()
```

---

## Call Graph: Key Flows

### Game Start (Title → Playing)
```
main._unhandled_input(ui_accept)
  └── main.start_game()
        ├── ui.hide() × 4 labels
        └── main.build_level()
              ├── main.clear_board()
              ├── grid generation (walls, bricks)
              ├── exit + treasure placement
              ├── board rendering (make_rect)
              ├── main.spawn_floaters()
              │     └── FloaterScene.instantiate() × N
              │           └── floater._ready()
              ├── main.start_bonus()
              └── state = "playing"
```

### Bomb Drop → Explosion → Chain Reaction
```
player._physics_process
  └── Input.is_action_just_pressed("drop_bomb")
        └── player.drop_bomb()
              ├── bombs_alive += 1
              ├── bomb.tscn.instantiate()
              │     ├── b.cell = cell
              │     ├── b.power = power
              │     └── b.placer = self
              └── main.register_bomb(b)
                    ├── bombs[b.cell] = b
                    └── entities.add_child(b)
                          └── bomb._ready()
                                └── Timer(FUSE=2.2s) → bomb.go_off()
                                      ├── main.remove_bomb(cell)
                                      ├── main.explode(cell, power)
                                      │     ├── Sfx.explode()
                                      │     ├── main.blast_cells(origin, power)
                                      │     │     ├── destroy_brick() per arm
                                      │     │     │     ├── Game.score += 10
                                      │     │     │     └── reveal_hidden()
                                      │     │     └── bombs[p].chain() → go_off() (recursion)
                                      │     ├── add_blast_tile() per cell
                                      │     │     └── BlastTileScene.instantiate()
                                      │     └── check_hazards()
                                      │           ├── player.death() if in blast
                                      │           └── floater.destroy() if in blast
                                      ├── placer.bombs_alive -= 1
                                      └── queue_free()
```

### Player Death → Respawn / Game Over
```
[floater.gd _physics_process: pixel overlap]
  └── player.death()
        └── died.emit()
              └── main._on_player_died()
                    ├── Sfx.die()
                    ├── state = "dying"
                    ├── Game.lives -= 1
                    ├── await 1.0s
                    ├── if lives <= 0:
                    │     └── main.game_over()
                    │           ├── state = "over"
                    │           ├── Game.save_high_score()
                    │           └── show "GAME OVER" MessageLabel
                    └── else:
                          └── main.respawn_player()
                                ├── reset position to SPAWN
                                ├── invincible = true
                                ├── flashing tween (2s)
                                ├── invincible = false
                                └── state = "playing"
```

### Stage Clear → Next Level
```
player._on_arrived()
  └── main.player_arrived(cell)
        ├── if items.has(c): apply_item()
        ├── if is_blast(c): player.death()
        └── elif c == exit_cell and exit_open:
              └── main.level_cleared()
                    ├── state = "clear"
                    ├── Game.score += bonus
                    ├── show "STAGE CLEAR"
                    ├── await 1.0s
                    ├── Game.level += 1
                    ├── reset player position
                    ├── player.bombs_alive = 0
                    └── main.build_level()  (next stage)
```

### Floater AI Decision (per cell arrival)
```
floater._physics_process
  ├── contact death check (pixel distance < CELL * 0.75)
  │     └── player.death()
  ├── if moving: return
  ├── choose_direction()
  │     ├── build options[] (walkable, no bomb)
  │     ├── if mood == 3 (red):
  │     │     └── line_to_player() → chase if visible
  │     ├── momentum: 55% keep facing
  │     ├── chase_chance: line_to_player() → hunt
  │     └── random: options.pick_random()
  └── try_step(facing)
        ├── cell += dir
        ├── tween position (move_time)
        └── _arrived()
              ├── moving = false
              └── if is_blast(cell): destroy()
                    └── main.floater_died(self)
                          ├── floaters_alive -= 1
                          ├── Game.score += points()
                          ├── Sfx.pop()
                          ├── queue_free()
                          └── if floaters_alive <= 0: exit_open = true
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
| `res://scenes/blast_tile.tscn` | PackedScene | main.gd (preload) |
| `res://scenes/floater.tscn` | PackedScene | main.gd (preload) |
| `res://scenes/player.tscn` | PackedScene | main.tscn (instance) |

---

## Godot Engine APIs Used

| API | Used By | Purpose |
|-----|---------|---------|
| `Node2D` | all scene scripts | Base node type |
| `CanvasLayer` | hud.gd | UI layer |
| `Label` | main.tscn | HUD text |
| `ColorRect` | main, player, floater, bomb, blast_tile | Placeholder graphics |
| `Timer` | bomb, blast_tile, floater, main | Fuses, lifetimes, bonuses |
| `Tween` | player, floater, main | Movement animation, flashing |
| `Input` | player.gd | Action polling |
| `InputEvent` | main.gd | `_unhandled_input` |
| `FileAccess` | game.gd | Save/load high score |
| `RandomNumberGenerator` | main.gd | Level generation |
| `AudioStreamPlayer` | sfx.gd | Sound playback |
| `get_tree()` | main, floater, hud | Scene tree access, groups, timers |
| `add_to_group()` | main, player, floater | Group membership |
| `get_nodes_in_group()` | main | Query floaters, player |
| `preload()` | main, player, sfx | Scene and resource loading |
| `instantiate()` | main, player | Scene instantiation |
| `queue_free()` | all | Node deletion |
| `create_tween()` | player, floater, main | Animation |
| `create_timer()` | main | Async delays |
| `signals` | player (died), bomb (timeout), etc. | Event communication |

---

## Summary Statistics

| Metric | Count |
|--------|-------|
| Scripts | 8 (.gd files) |
| Scenes | 5 (.tscn files) |
| Autoloads | 2 (Game, Sfx) |
| Audio assets | 5 (.wav files) |
| Total functions (approx) | ~55 |
| Group registrations | 3 ("main", "player", "floaters") |
| Signal connections | ~8 |
| External file dependencies | 11 (5 wav, 4 tscn, 1 save, 1 project) |
