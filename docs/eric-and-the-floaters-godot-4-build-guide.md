# Eric and the Floaters - a Bomberman clone in Godot 4

Version: 1.10 (December 28, 2026). Tracks spec v1.5.

Classic 1983 Hudson Soft design, rebuilt as a learning project. You play Eric, you plant bombs, you blow up bricks, you kill floaters, you die to your own bombs because you got greedy. Every lesson below maps a game mechanic to a Godot concept, because the point of a pet project is, hopefully, learning.

## Rules recap (your spec, pinned)

- 2D grid game. Eric moves cell by cell.
- Two wall types: indestructible walls, destructible bricks.
- Bombs explode after a fuse, blasting a cross pattern. Blast destroys bricks and kills Eric and floaters.
- Destroyed bricks can reveal treasure (pickups) or the level exit.
- The level exit only works when all floaters are dead.
- Levels are random. Each level adds more floaters and more bricks.
- Eric dies if caught in an explosion, including his own. Darwinism.

## Reference: the original, from your screenshots

You saved five screens from the original under `~\OneDrive\Code\Eric\screens`: main menu, gameplay with two floaters, a treasure, the exit, and an explosion. What they establish:

- The HUD reads SCORE, BONUS, STAGE, ERICS. Not "level", not "lives". The original has opinions on vocabulary and we are going to respect them.
- The title screen shows the game title, a BONUS POINTS table, a controls list, SCORE and HIGH SCORE, and "PRESS SPACE KEY TO START GAME".
- The BONUS counter is per-stage: a fresh stage reads 01000, later moments read 840, 740, 490. It ticks down during play. It is a stopwatch and a stake in one number.
- The controls table lists W/A/D/X (and alternates I/J/L/M) plus SPACE for the bomb. Yes, X for down. 1983 was a different country. You will use S, because you are not a masochist.
- Cross-checked with the documented history: ZX Spectrum floaters have no faces; their mood is shown by color (yellow calm, sky blue transitioning, pink worried, red hunting). Treasure in the original is score bonuses, not stat upgrades, and the exit hides inside the walls.

## Milestone roadmap

| Milestone | You build | You learn |
|---|---|---|
| M0 | Project, settings, input map | Godot editor, project settings, actions |
| M1 | Board, walls, random generator | Nodes, scenes, arrays, functions |
| M2 | Eric's movement | Tweens, input, grid math |
| M3 | Bombs, blasts, destructible bricks | Timers, signals, dictionaries, recursion (chain reactions) |
| M4 | Floaters, death, lives | Scene instancing, AI, game state |
| M5 | Exit, treasures, level progression | Game loop design, difficulty scaling |
| M6 | Title screen, authentic HUD, polish backlog | UI layers, timers, juice |

Do them in order. Each milestone ends with something playable, which matters enormously for motivation. If you jump straight to M5 you will end up with 400 lines of untested code and a folder named `final_final_v3`.

---

## M0: Project setup

Install Godot 4.8 stable (this guide is verified against 4.8.stable; 4.7 works too) from godotengine.org. On Fedora the official x86_64 binary runs fine, no installation needed, or grab the Flatpak. Your RTX 3060 will not even notice this game exists.

Create a new project with these settings (Project Settings, or set them at creation time):

- Display → Window → Size: viewport `240 x 224`. That is 15 cells wide (240/16), 13 cells tall (208/16) plus a 16px HUD strip.
- Display → Window → Stretch: Mode `canvas_items`, Aspect `keep`, Scale `1`. Pixel-perfect retro.
- Rendering → Textures: default texture filter `Nearest`. Never bilinear-filter a pixel art game unless you enjoy the look of melted plastic.
- Viewport width/height override (window size): `240 x 224` — the game window IS the 240x224 screen, 1:1. If that feels tiny on a big monitor, raise the override and the stretch scale together by the same integer (2x = 480x448, 4x = 960x896), never one without the other.
- Display → Window → DPI: turn OFF "Allow HiDPI" (`window/dpi/allow_hidpi=false`) so the OS content scale never stacks on top of the game scale.
- Note: pressing F5 runs the project possibly embedded in the editor window, where window-size overrides don't apply and a fixed stretch scale can crop the screen. For an exact 240x224 view, run the project in its own window (the dropdown next to ▶ → "Run Project in a New Window") or run a standalone export. Don't resize the window or set `content_scale_factor` from game code — it fights the editor's embedded view.

Folder layout:

```
res://
  scenes/   main.tscn, player.tscn, floater.tscn, bomb.tscn, blast_tile.tscn
  scripts/  game.gd, sfx.gd, main.gd, hud.gd, player.gd, floater.gd, bomb.gd, blast_tile.gd
  assets/   (sprites land here later)
```

Input map (Project Settings → Input Map), add these actions:

| Action | Keys |
|---|---|
| move_up | W, Up |
| move_down | S, Down |
| move_left | A, Left |
| move_right | D, Right |
| drop_bomb | Space |

Tip: when adding key events, set the Physical Keycode (toggle in the key picker). Physical keys map by position, so WASD works on AZERTY too. Literally free internationalization.

One more binding: the title screen and the GAME OVER restart both listen for the built-in `ui_accept` action, and the original promises "PRESS SPACE KEY TO START GAME" — so pin Space (and Enter) on `ui_accept` in Project Settings → Input Map. Godot's defaults usually cover both, but don't rely on it: the title prompt makes Space a promise.

Future-proofing the gamepad requirement (spec v1.2): Godot input actions accept several events, so add Joypad events to these same five actions now, left stick axes for directions and a button for the bomb. Zero code changes later: `Input.is_action_pressed` does not care where the event came from, and that is the entire cost of controller support.

Make `scripts/game.gd`, then register it as an autoload (Project Settings → Globals → Add, name it `Game`). Autoloads are singletons: one instance, always alive, global namespace. Perfect for score and lives, terrible for anything with a position. Common rookie move: putting the whole game in an autoload. Don't. The autoload only remembers.

```gdscript
# game.gd - autoload registered as "Game"
extends Node

const COLS := 15
const ROWS := 13
const CELL := 16   # pixels per cell
const HUD := 16    # HUD strip height

var level := 1
var score := 0
var lives := 3

func _ready() -> void:
	Engine.time_scale = 0.75   # global game speed; 1.0 feels too fast, 0.75 is the sweet spot

func reset_run() -> void:
	level = 1
	score = 0
	lives = 3

func cell_center(c: Vector2i) -> Vector2:
	# Pixel position of the center of a cell, local to the Field node.
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)

func cell_topleft(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL)
```

---

## Architecture: the grid is the game

The most important design decision of the whole project, made before a single sprite: the board lives in a 2D array, and everything else is just makeup. Each cell is one of four kinds: `EMPTY`, `WALL`, `BRICK`, `EXIT`. Movement, explosions, AI, they all read and write that array. Nodes only render what the array says.

Second decision: no physics engine. No `CharacterBody2D`, no `Area2D`, no collision shapes. Every collision is a coordinate lookup, because in a grid game "is this cell occupied" is one array access. Adding a physics engine to a Bomberman clone is like bringing a forklift to pick up a coin. Physics earns its keep when things move freely; here everything snaps to 16 pixels.

Scene tree for `main.tscn`:

```
Main (Node2D, main.gd)
├── Field (Node2D, at position 0,16 - shifts the play field below the HUD)
│   ├── Board (Node2D)        # wall and brick rectangles
│   ├── Items (Node2D)        # revealed treasures
│   ├── Blasts (Node2D)      # explosion tiles
│   └── Entities (Node2D)
│       └── Player (instance of player.tscn)
└── UI (CanvasLayer)
    ├── ScoreLabel (Label)
    ├── BonusLabel (Label)
    ├── StageLabel (Label)
    ├── EricsLabel (Label)
    ├── MessageLabel (Label)
    └── TitleLabel (Label)
```

Rows and columns: `grid[y][x]`, `y` grows downward. Column 0 and row 0 are the top-left. The player spawns at cell `(1, 11)`, bottom-left. Not `(0, 12)`, that spot is a wall.

---

## M1: The board and the random generator

`main.gd` owns the board, the rules and the entities. It is the conductor; the other scripts are musicians who keep asking the conductor what to do next.

```gdscript
# main.gd
extends Node2D

enum Kind { EMPTY, WALL, BRICK, EXIT }

const PLAYER_SPAWN := Vector2i(1, Game.ROWS - 2)
const FILL_BASE := 0.40       # brick density on level 1
const FILL_STEP := 0.03       # extra density per level
const FILL_MAX := 0.75
const TREASURES_PER_LEVEL := 4   # one brick per treasure type

const BombScene := preload("res://scenes/bomb.tscn")
const BlastTileScene := preload("res://scenes/blast_tile.tscn")
const FloaterScene := preload("res://scenes/floater.tscn")

var grid: Array = []          # grid[y][x] -> Kind
var bricks_gfx: Dictionary = {}   # Vector2i -> ColorRect
var buried: Dictionary = {}       # Vector2i -> "exit" | "bomb" | "power" | "speed" | "life" (named "buried": Node2D has a native "hidden" member in Godot 4.8)
var items: Dictionary = {}        # Vector2i -> item id (revealed, waiting for pickup)
var items_gfx: Dictionary = {}    # Vector2i -> ColorRect
var bombs: Dictionary = {}        # Vector2i -> Bomb
var blasts: Dictionary = {}       # Vector2i -> BlastTile
var exit_cell := Vector2i(-1, -1)
var exit_open := false
var exit_gfx: ColorRect
var floaters_alive := 0
var state := "playing"            # "playing" | "dying" | "clear" | "over"

@onready var field: Node2D = $Field
@onready var board: Node2D = $Field/Board
@onready var items_node: Node2D = $Field/Items
@onready var blasts_node: Node2D = $Field/Blasts
@onready var entities: Node2D = $Field/Entities
@onready var player = $Field/Entities/Player

func _ready() -> void:
	add_to_group("main")
	player.main = self   # children's @onready run before ours; hand them the reference directly
	build_level()

# ---------- helpers ----------

func kind_at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= Game.COLS or c.y >= Game.ROWS:
		return Kind.WALL   # outside the board counts as wall
	return grid[c.y][c.x]

func is_walkable(c: Vector2i) -> bool:
	var k := kind_at(c)
	return k == Kind.EMPTY or k == Kind.EXIT

func is_blast(c: Vector2i) -> bool:
	return blasts.has(c)

func has_bomb(c: Vector2i) -> bool:
	return bombs.has(c)
```

Level generation, step by step:

```gdscript
# ---------- level generation (M1) ----------

func build_level() -> void:
	clear_board()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# 1) Walls: the border plus the classic pillar pattern.
	# Every cell where both coordinates are even is a wall. That one line
	# builds the entire Bomberman maze: border + pillars.
	grid = []
	for y in Game.ROWS:
		var row := []
		for x in Game.COLS:
			var kind = Kind.EMPTY
			if x % 2 == 0 and y % 2 == 0:
				kind = Kind.WALL
			row.append(kind)
		grid.append(row)

	# 2) Bricks: density grows with the level. Your spec, in one line.
	var fill := minf(FILL_BASE + FILL_STEP * (Game.level - 1), FILL_MAX)
	var brick_cells: Array[Vector2i] = []
	for y in Game.ROWS:
		for x in Game.COLS:
			var c := Vector2i(x, y)
			if kind_at(c) != Kind.EMPTY: continue
			if in_spawn_corner(c): continue
			if rng.randf() < fill:
				grid[y][x] = Kind.BRICK
				brick_cells.append(c)

	# 3) Guarantee the spawn corner is survivable: an L of three free cells.
	for c in [Vector2i(1, Game.ROWS - 2), Vector2i(2, Game.ROWS - 2), Vector2i(1, Game.ROWS - 3)]:
		grid[c.y][c.x] = Kind.EMPTY
		brick_cells.erase(c)

	# Corner case, literally: a level with almost no bricks. Regenerate.
	if brick_cells.size() < 6:
		build_level()
		return

	# 4) Hide the exit under the brick farthest from spawn.
	brick_cells.sort_custom(func(a, b):
		return manhattan(a, PLAYER_SPAWN) > manhattan(b, PLAYER_SPAWN))
	exit_cell = brick_cells[0]
	buried[exit_cell] = "exit"

	# 5) Hide one treasure of each type under four random other bricks.
	var types := ["bomb", "power", "speed", "life"]
	types.shuffle()
	for i in mini(TREASURES_PER_LEVEL, brick_cells.size() - 1):
		var c := brick_cells[1 + i]   # index 0 is the exit brick
		buried[c] = types[i]

	# 6) Draw everything and spawn floaters.
	for y in Game.ROWS:
		for x in Game.COLS:
			var c := Vector2i(x, y)
			if kind_at(c) == Kind.WALL:
				board.add_child(make_rect(c, Color(0.25, 0.25, 0.35)))
			elif kind_at(c) == Kind.BRICK:
				var r := make_rect(c, Color(0.8, 0.45, 0.15))
				board.add_child(r)
				bricks_gfx[c] = r

	spawn_floaters()
	exit_open = false
	state = "playing"

func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func in_spawn_corner(c: Vector2i) -> bool:
	return manhattan(c, PLAYER_SPAWN) <= 1

func clear_board() -> void:
	bombs.clear()
	blasts.clear()
	items.clear()
	buried.clear()
	bricks_gfx.clear()
	exit_gfx = null
	for child in board.get_children(): child.queue_free()
	for child in items_node.get_children(): child.queue_free()
	for child in blasts_node.get_children(): child.queue_free()
	for child in entities.get_children():
		if child != player: child.queue_free()
	if is_instance_valid(items_gfx.get(PLAYER_SPAWN, null)): pass # items_gfx cleared with Items node
	items_gfx.clear()
```

Placeholders: colored rectangles, zero art required. Later you swap each `make_rect` for a `Sprite2D` with a 16x16 PNG; the game logic never notices. The function:

```gdscript
func make_rect(c: Vector2i, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = Game.cell_topleft(c)
	r.size = Vector2(Game.CELL, Game.CELL)
	r.color = color
	return r
```

Note the reachability subtlety: any brick is always adjacent to a corridor cell (the pillar pattern guarantees corridors one cell wide between pillars), so you can always bomb your way to any brick, including the hidden exit. The original game relied on the same property. If you want paranoid mode later, write a flood fill from the spawn cell and verify the exit region is reachable. Good exercise, not required.

Done when: you can run the scene and see a different random maze every time, walls in the right pattern, more bricks after you bump `Game.level` manually.

---

## M2: Eric moves

`player.tscn`: a `Node2D` root with just a script attached (still no art). Give the root node the name `Player` and instantiate it inside `Entities` in `main.tscn`.

```gdscript
# player.gd
extends Node2D

signal died

const BASE_MOVE_TIME := 0.16       # seconds per cell, affects game feel
const SPAWN := Vector2i(1, Game.ROWS - 2)
const START_MAX_BOMBS := 1         # power-ups reset to these at every stage clear (M5)
const START_POWER := 2             # blast arm length; the minimum radius
const START_SPEED_LEVEL := 0

var cell: Vector2i = SPAWN
var facing := Vector2i.DOWN
var moving := false
var max_bombs := START_MAX_BOMBS
var power := START_POWER           # blast arm length
var speed_level := START_SPEED_LEVEL  # treasure upgrades
var bombs_alive := 0
var invincible := false

var main: Node   # assigned by main.gd (children's @onready run before main joins the group)
var _just_entered_playing := false

func _ready() -> void:
	add_to_group("player")
	cell = SPAWN
	position = Game.cell_center(cell)
	var sprite := ColorRect.new()
	sprite.position = Vector2(-8, -8)
	sprite.size = Vector2(16, 16)
	sprite.color = Color(0, 0, 0)   # ERIC placeholder: a black block until real art lands
	add_child(sprite)

func _physics_process(_delta: float) -> void:
	if main.state != "playing":
		_just_entered_playing = true
		return
	if not moving:
		var dir := read_input()
		if dir != Vector2i.ZERO:
			facing = dir
			try_step(dir)
	# Skip bomb input on the first frame of "playing": the SPACE that started the game
	# (M6 title screen) is still held and would otherwise drop a bomb immediately.
	if _just_entered_playing:
		_just_entered_playing = false
	elif Input.is_action_just_pressed("drop_bomb"):
		drop_bomb()

func read_input() -> Vector2i:
	if Input.is_action_pressed("move_up"): return Vector2i.UP
	if Input.is_action_pressed("move_down"): return Vector2i.DOWN
	if Input.is_action_pressed("move_left"): return Vector2i.LEFT
	if Input.is_action_pressed("move_right"): return Vector2i.RIGHT
	return Vector2i.ZERO

func try_step(dir: Vector2i) -> void:
	var target := cell + dir
	if not main.is_walkable(target): return
	if main.has_bomb(target): return   # you can stand ON your bomb, not walk back into it
	cell = target
	moving = true
	var delay := BASE_MOVE_TIME * pow(0.88, speed_level)
	var tw := create_tween()
	tw.tween_property(self, "position", Game.cell_center(cell), delay)
	tw.finished.connect(_on_arrived)

func _on_arrived() -> void:
	moving = false
	main.player_arrived(cell)

func drop_bomb() -> void:
	if bombs_alive >= max_bombs: return
	if main.has_bomb(cell): return
	bombs_alive += 1
	var b := preload("res://scenes/bomb.tscn").instantiate()
	b.cell = cell
	b.power = power
	b.placer = self
	main.register_bomb(b)

func death() -> void:
	if invincible: return
	died.emit()
```

Notes worth understanding, not just copying:

- Movement is a tween between cell centers. The tween is your animation; pressing a direction mid-move does nothing until arrival. That reproduces the deliberate, slightly stiff Bomberman feel. Smooth analog movement would be easier to write and feel completely wrong.
- `is_walkable` plus `has_bomb` is the entire collision system, four lines.
- `player_arrived` is the hook M5 uses for pickups and the exit.

Done when: Eric walks the corridors, stops at walls and bricks, can't leave the board.

---

## M3: Bombs, blasts, and productive vandalism

`bomb.tscn`: `Node2D` root, script attached, nothing else needed yet.

```gdscript
# bomb.gd
extends Node2D

const FUSE := 2.2   # seconds

var cell: Vector2i
var power := 2
var placer: Node   # named "placer": Node2D already has a native "owner" member in Godot 4.8
var triggered := false

var main: Node   # assigned by main.gd (children's @onready run before main joins the group)

func _ready() -> void:
	position = Game.cell_center(cell)
	var r := ColorRect.new()
	r.position = Vector2(-8, -8)
	r.size = Vector2(16, 16)
	r.color = Color(0.1, 0.8, 0.2)   # green bomb
	add_child(r)
	var fuse := Timer.new()
	fuse.wait_time = FUSE
	add_child(fuse)
	fuse.timeout.connect(go_off)
	fuse.start()

func go_off() -> void:
	if triggered: return
	triggered = true
	main.remove_bomb(cell)
	main.explode(cell, power)
	if is_instance_valid(placer):
		placer.bombs_alive -= 1
	queue_free()

func chain() -> void:
	# A blast reached this bomb before its fuse ran out. Rude, but effective.
	go_off()
```

The blast is the heart of the game. It propagates in the four cardinal directions, one cell at a time, stopping at walls, destroying exactly one brick per arm, and detonating any bomb it meets:

```gdscript
# main.gd, explosion section (M3)

func register_bomb(b) -> void:
	b.main = self
	bombs[b.cell] = b
	entities.add_child(b)

func remove_bomb(c: Vector2i) -> void:
	bombs.erase(c)

func explode(origin: Vector2i, power: int) -> void:
	for c in blast_cells(origin, power):
		add_blast_tile(c)
	check_hazards()

func blast_cells(origin: Vector2i, power: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [origin]
	for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var p := origin
		for i in power:
			p += dir
			var k := kind_at(p)
			if k == Kind.WALL: break
			cells.append(p)
			if k == Kind.BRICK:
				destroy_brick(p)
				break
			if bombs.has(p):
				bombs[p].chain()   # recursion in disguise: chain reactions
				break
	return cells

func add_blast_tile(c: Vector2i) -> void:
	if blasts.has(c): return
	var bt := BlastTileScene.instantiate()
	bt.cell = c
	bt.main = self
	blasts[c] = bt
	blasts_node.add_child(bt)

func remove_blast(c: Vector2i) -> void:
	blasts.erase(c)

func destroy_brick(c: Vector2i) -> void:
	if kind_at(c) != Kind.BRICK: return
	grid[c.y][c.x] = Kind.EMPTY
	if bricks_gfx.has(c):
		bricks_gfx[c].queue_free()
		bricks_gfx.erase(c)
	Game.score += 10
	reveal_hidden(c)

func reveal_hidden(c: Vector2i) -> void:
	if not buried.has(c): return
	var what: String = buried[c]
	buried.erase(c)
	if what == "exit":
		grid[c.y][c.x] = Kind.EXIT
		exit_gfx = make_rect(c, Color(0.05, 0.05, 0.15))   # the door, inert until unlocked
		board.add_child(exit_gfx)
	else:
		# A treasure lies on the floor until Eric walks over it.
		items[c] = what
		var r := make_rect(c, Color(0.9, 0.85, 0.2))
		items_node.add_child(r)
		items_gfx[c] = r

func check_hazards() -> void:
	if state != "playing": return
	var p = get_tree().get_first_node_in_group("player")
	if p and is_blast(p.cell):
		p.death()
	for f in get_tree().get_nodes_in_group("floaters"):
		if is_blast(f.cell):
			f.destroy()
```

`blast_tile.tscn`: `Node2D` root plus this script.

```gdscript
# blast_tile.gd
extends Node2D

const LIFETIME := 0.45

var cell: Vector2i

var main: Node   # assigned by main.gd (children's @onready run before main joins the group)

func _ready() -> void:
	position = Game.cell_center(cell)
	var r := ColorRect.new()
	r.position = Vector2(-8, -8)
	r.size = Vector2(16, 16)
	r.color = Color(1.0, 0.6, 0.1)
	add_child(r)
	var t := Timer.new()
	t.wait_time = LIFETIME
	add_child(t)
	t.timeout.connect(_fade)
	t.start()

func _fade() -> void:
	main.remove_blast(cell)
	queue_free()
```

Why death checks run twice: `check_hazards` catches an entity standing in a fresh blast, and each entity's arrival callback (next milestones) catches an entity walking into a live blast. Two cheap checks instead of one clever physics setup that would still miss edge cases.

Done when: you can bomb bricks, reveal items and the exit door, blow yourself up, and watch two adjacent bombs chain-detonate. If chain reactions don't make you smile at least once, quit game dev now and take up accounting.

---

## M4: Floaters, death, and stakes

Floaters use the same grid-tween movement as Eric, minus the input mapping, plus a brain the size of a thimble. At each cell they pick a direction: keep going straight with 55% probability, chase if the player is in open line of sight, otherwise random.

`floater.tscn`: `Node2D` root plus script. Floaters are spawned by `main.gd`, not placed in the scene.

```gdscript
# floater.gd
extends Node2D

var cell: Vector2i
var facing := Vector2i.ZERO
var moving := false
var chase_chance := 0.15     # set by main on spawn
var move_time := 0.22        # set by main on spawn

var main: Node   # assigned by main.gd (children's @onready run before main joins the group)

func _ready() -> void:
	add_to_group("floaters")
	position = Game.cell_center(cell)

func _physics_process(_delta: float) -> void:
	if main.state != "playing": return
	# Contact death, faithful to 1983: pixel overlap, not cell sharing.
	# The check runs before the moving guard, so pass-throughs kill too.
	var p := get_tree().get_first_node_in_group("player")
	if p and position.distance_to(p.position) < Game.CELL * 0.75:
		p.death()
		return
	if moving: return
	choose_direction()
	if facing == Vector2i.ZERO: return
	try_step(facing)

func choose_direction() -> void:
	var options: Array[Vector2i] = []
	for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var t: Vector2i = cell + dir
		if main.is_walkable(t) and not main.has_bomb(t):
			options.append(dir)
	if options.is_empty():
		facing = Vector2i.ZERO   # entombed by bricks. The wall always wins.
		return
	if facing in options and randf() < 0.55:
		return   # momentum: floaters look less nervous when they commit
	var to_player: Vector2i = main.line_to_player(cell)
	if to_player in options and randf() < chase_chance:
		facing = to_player
	else:
		facing = options.pick_random()

func try_step(dir: Vector2i) -> void:
	cell = cell + dir
	moving = true
	var tw := create_tween()
	tw.tween_property(self, "position", Game.cell_center(cell), move_time)
	tw.finished.connect(_arrived)

func _arrived() -> void:
	moving = false
	if main.is_blast(cell):
		destroy()

func destroy() -> void:
	main.floater_died(self)
```

Authentic floaters have moods, not dice. The originals shift color states, and the color is at once the danger and the payout: yellow (calm, low points), sky blue (transitioning), pink (worried), red (hunting you personally, top points). A red floater drops everything and follows you, which is exactly how you lure them around a corner into a bomb. The ZX floaters had no faces; the mood is the face. Add this to `floater.gd`:

```gdscript
# floater.gd additions: moods, the authentic difficulty curve

const MOOD_COLORS := [
	Color(0.95, 0.85, 0.2),   # 0 yellow  - calm,    30 pts
	Color(0.3, 0.7, 1.0),     # 1 sky blue - cruising, 80 pts
	Color(1.0, 0.5, 0.8),     # 2 pink    - worried,  130 pts
	Color(0.9, 0.15, 0.1),    # 3 red     - hunting,  180 pts
]

var mood := 0
var visual: ColorRect

# in _ready(), after add_to_group:
visual = ColorRect.new()
visual.position = Vector2(-8, -8)
visual.size = Vector2(16, 16)
visual.color = MOOD_COLORS[mood]
add_child(visual)
var anger := Timer.new()
anger.wait_time = randf_range(3.0, 8.0) / (1.0 + 0.15 * (Game.level - 1))   # they don't consult each other; spec §8: escalation quickens per stage
add_child(anger)
anger.timeout.connect(_escalate)
anger.start()

func _escalate() -> void:
	if mood < 3:
		mood += 1
		visual.color = MOOD_COLORS[mood]
		move_time = maxf(move_time * 0.85, 0.12)   # anger makes you quicker
		anger.wait_time = randf_range(3.0, 8.0) / (1.0 + 0.15 * (Game.level - 1))   # spec §8: faster on later stages

func force_red() -> void:
	# spec §6: BONUS reaching zero turns every live floater red at once.
	move_time = maxf(move_time * pow(0.85, 3 - mood), 0.12)
	mood = 3
	visual.color = MOOD_COLORS[mood]

# in choose_direction(), before the momentum check:
if mood == 3:
	var to_player: Vector2i = main.line_to_player(cell)
	if to_player in options:
		facing = to_player
		return   # red ones commit. that is the whole personality.

func points() -> int:
	return [30, 80, 130, 180][mood]
```

Drop the `chase_chance` from the base version or keep it as a floor for non-red hunting; the mood timer now carries difficulty escalation. Player luring becomes an actual tactic: let a red one see you, walk it into a freshly planted bomb, collect 180 points. Trapping dumb enemies is easy; enemies that want you, that's a puzzle.

In `main.gd`:

```gdscript
# main.gd, floaters and death (M4)

func spawn_floaters() -> void:
	var count := 2 + int((Game.level - 1) / 2.0)
	count = mini(count, 8)               # your difficulty curve: more floaters
	var speed := maxf(0.22 - 0.005 * Game.level, 0.15)
	var chance := minf(0.03 * Game.level, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var placed := 0
	while placed < count:
		var c := Vector2i(rng.randi_range(1, Game.COLS - 2), rng.randi_range(1, Game.ROWS - 2))
		if not is_walkable(c): continue
		if manhattan(c, PLAYER_SPAWN) < 8: continue   # no execution at spawn
		var f := FloaterScene.instantiate()
		f.cell = c
		f.move_time = speed
		f.chase_chance = chance
		f.main = self
		entities.add_child(f)
		placed += 1
	floaters_alive = count

func line_to_player(from: Vector2i) -> Vector2i:
	var p: Vector2i = player.cell
	var dir := Vector2i.ZERO
	if p.y == from.y: dir = Vector2i(signi(p.x - from.x), 0)
	elif p.x == from.x: dir = Vector2i(0, signi(p.y - from.y))
	if dir == Vector2i.ZERO: return Vector2i.ZERO
	var c := from + dir
	while c != p:
		var k := kind_at(c)
		if k == Kind.WALL or k == Kind.BRICK: return Vector2i.ZERO
		c += dir
	return dir

func floater_died(f) -> void:
	if state != "playing": return
	floaters_alive -= 1
	Game.score += f.points()   # 30/80/130/180: angry floaters pay better
	f.queue_free()
	if floaters_alive <= 0:
		exit_open = true   # door unlocked: the level goal now exists
		if is_instance_valid(exit_gfx):
			exit_gfx.color = Color(0.2, 0.9, 0.4)   # lit: the way out is open

func player_arrived(c: Vector2i) -> void:
	if items.has(c):
		apply_item(items[c], c)
	if is_blast(c):
		player.death()
	elif c == exit_cell and exit_open:
		level_cleared()

func _on_player_died() -> void:
	if state == "dying" or state == "over": return   # a blast can hit twice (cell check + arrival callback); die once
	state = "dying"
	Game.lives -= 1
	await get_tree().create_timer(1.0).timeout
	if Game.lives <= 0:
		game_over()
	else:
		respawn_player()

func respawn_player() -> void:
	player.cell = player.SPAWN
	player.position = Game.cell_center(player.SPAWN)
	player.invincible = true
	player.show()
	var tw := create_tween().set_loops(10)
	tw.tween_property(player, "modulate:a", 0.2, 0.1)
	tw.tween_property(player, "modulate:a", 1.0, 0.1)
	await tw.finished
	player.invincible = false
	state = "playing"

func game_over() -> void:
	state = "over"
	# Label added in M6 shows "GAME OVER, press Enter". Restart logic below.
```

Wire the death signal: in `main._ready()` after `build_level()`, add `player.died.connect(_on_player_died)` and `player.hide()` during the dying wait if you want them invisible while the explosion settles.

Done when: floaters wander, dodge nothing, occasionally hunt you through open corridors, die to blasts, and the exit unlocks when the last one pops. Contact kills on pixel overlap, mid-move pass-through included: brushing past a floater in a corridor is death, exactly as unfair as 1983 intended. You can also die like an idiot standing next to your own bomb, which is the authentic Eric experience.

---

## M5: Treasures, the exit, and the game loop

Treasures were revealed in M3; here is what they do, plus level progression. Per spec v1.5: four bricks per stage hide one treasure each, one of every type (bomb, power, speed, life). Bomb, power and speed are capped per stage (3 bombs, 5 blast power, 3 speed) because those stats reset at every stage clear; ERICS are capped per run at 5. A treasure collected at the cap still pays its 500 points; only the stat is wasted.

```gdscript
# main.gd, items and progression (M5)

func apply_item(what: String, c: Vector2i) -> void:
	items.erase(c)
	if items_gfx.has(c):
		items_gfx[c].queue_free()
		items_gfx.erase(c)
	Game.score += 500
	match what:
		"bomb":
			player.max_bombs = mini(player.max_bombs + 1, 3)       # level cap: 3
		"power":
			player.power = mini(player.power + 1, 5)               # level cap: 5
		"speed":
			player.speed_level = mini(player.speed_level + 1, 3)   # level cap: 3
		"life":
			Game.lives = mini(Game.lives + 1, 5)                   # run cap: 5 ERICS

Authenticity note: in the 1983 game the wall prizes are treasure chests worth bonus points, not stat upgrades. The bomb-count and firepower pickups arrived with later Bomberman games. Keep the pickups, they teach more and they are fun, but know you are playing the 1985 remix. For museum-grade accuracy, make `apply_item` just do `Game.score += 500` and let the BONUS counter carry the tension.

func level_cleared() -> void:
	state = "clear"
	Game.score += 1000 + 100 * Game.level   # temporary placeholder; M6 replaces this with the banked BONUS per spec §6
	await get_tree().create_timer(1.0).timeout
	Game.level += 1
	player.cell = player.SPAWN
	player.position = Game.cell_center(player.SPAWN)
	player.bombs_alive = 0   # clear_board() frees live bombs without go_off(); keep the counter honest
	# Power-ups reset each level: one bomb, minimum blast radius, base speed. ERICS carry over.
	player.max_bombs = player.START_MAX_BOMBS
	player.power = player.START_POWER
	player.speed_level = player.START_SPEED_LEVEL
	build_level()
```

Full run restart, in `main.gd`:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if state != "over": return
	if event.is_action_pressed("ui_accept"):
		Game.reset_run()
		get_tree().reload_current_scene()
```

Done when: a full run exists. Die, respawn, run dry of lives, restart. Clear a level, see a denser next level with more floaters. Pick up loot, feel stronger. That loop, from title to death, is the entire product; everything else is garnish.

---

## M6: HUD and polish backlog

HUD, in the original's vocabulary: not "LEVEL", "STAGE". Not "LIVES", "ERICS". Your screenshots spell it out and the original deserves the respect. Six controls in the `UI` CanvasLayer at the top (y around 0..16): ScoreLabel, BonusLabel, StageLabel, EricsLabel, MessageLabel (centered on the field, for GAME OVER / STAGE CLEAR) and TitleLabel (ERIC AND THE FLOATERS, PRESS SPACE KEY TO START GAME).

```gdscript
# hud.gd - attach to the UI CanvasLayer
extends CanvasLayer

func _process(_delta: float) -> void:
	var main := get_tree().get_first_node_in_group("main")
	if main == null: return
	$ScoreLabel.text = "SCORE: %06d" % Game.score
	$BonusLabel.text = "BONUS: %05d" % main.bonus
	$StageLabel.text = "STAGE: %d" % Game.level
	$EricsLabel.text = "ERICS: %d" % Game.lives
	$HighScoreLabel.text = "HIGH SCORE: %06d" % Game.high_score
```

The BONUS counter, straight from your screenshots: fresh stages read 01000, later moments read 840, 740, 490. It ticks down during play, so it is a stopwatch and a stake at once: dawdle and your clear bonus evaporates. In `main.gd`:

```gdscript
# main.gd, the bonus stopwatch (M6)

var bonus := 1000
var bonus_timer: Timer

func start_bonus() -> void:
	if is_instance_valid(bonus_timer):   # one timer per stage; don't stack a new one per level
		bonus_timer.stop()
		bonus_timer.queue_free()
	bonus = 1000
	bonus_timer = Timer.new()
	bonus_timer.wait_time = 0.25
	bonus_timer.timeout.connect(func():
		if state != "playing" or bonus <= 0: return
		bonus -= 1
		if bonus == 0:
			for f in get_tree().get_nodes_in_group("floaters"):
				f.force_red()   # spec §6: BONUS at zero, every live floater hunts
	)
	add_child(bonus_timer)
	bonus_timer.start()
```

Call `start_bonus()` at the end of `build_level()`. In `level_cleared()`, bank it — spec §6, not optional: replace the temporary flat `Game.score += 1000 + 100 * Game.level` from M5 with `Game.score += bonus`. And BONUS hitting zero is hostile by spec: the timer above already forces every live floater red via `force_red()` (added to floater.gd in M4). The step metronome gets a lot more urgent when the whole maze is hunting you.

Title screen: add a "title" state, entered in `_ready()` instead of "playing". Defer `build_level()` until the player presses Space (catch `ui_accept` in `_unhandled_input` while `state == "title"` — Space is pinned to `ui_accept` in M0), show TitleLabel, hide it once playing. The title also shows the controls list and HIGH SCORE: add ControlsLabel and HighScoreLabel to the UI layer (e.g. "WASD/ARROWS MOVE, SPACE BOMB") and hide them once playing. (The original's BONUS POINTS table was tried as a BonusTableLabel and later removed; the BONUS counter already lives in the HUD.) High score persistence is a requirement (spec v1.2), not a nicety — see below.

High score persistence, now a requirement (spec v1.2) and not a nicety. Godot gives you `user://`, a writable per-game directory that survives restarts:

```gdscript
# game.gd additions: high score

const SAVE_PATH := "user://eric.save"
var high_score := 0

func load_high_score() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f:
		high_score = f.get_var()
		f.close()

func save_high_score() -> void:
	if score > high_score:
		high_score = score
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_var(high_score)
		f.close()
```

Call `load_high_score()` in `_ready()` and `reset_run()`, call `save_high_score()` in `game_over()`, and show HIGH SCORE on the title screen. The loop the original drew on its own menu, closed in ten lines.

Sound, the full set per spec v1.4: five effects, one autoload, zero background music. The ZX Spectrum got all of this out of a 1-bit beeper, which is both an excuse and a target: short, harsh, square-flavored blips, no fidelity anywhere. Generate the samples with jsfxr (free, runs in the browser, exports .wav) and drop them in `res://assets/sfx/`: step_high, step_low, explosion, pop, death.

A second autoload, registered as `Sfx`, with a small player pool so overlapping sounds do not cut each other off (an explosion should not silence a pop that lands the same frame):

```gdscript
# sfx.gd - autoload registered as "Sfx"
extends Node

const STEP_HIGH := preload("res://assets/sfx/step_high.wav")
const STEP_LOW := preload("res://assets/sfx/step_low.wav")
const EXPLOSION := preload("res://assets/sfx/explosion.wav")
const POP := preload("res://assets/sfx/pop.wav")
const DEATH := preload("res://assets/sfx/death.wav")

var _step_high := false
var _pool: Array[AudioStreamPlayer] = []

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func _play(stream: AudioStream) -> void:
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	_pool[0].stream = stream   # pool full: the oldest sound loses
	_pool[0].play()

func step() -> void:
	_step_high = not _step_high
	_play(STEP_HIGH if _step_high else STEP_LOW)

func explode() -> void:
	_play(EXPLOSION)

func pop() -> void:
	_play(POP)

func die() -> void:
	_play(DEATH)
```

Four hooks in code you already have, one line each:

- player.gd, in `try_step`, right after `moving = true`: `Sfx.step()`. The toggle walks high, low, high, low, one note per cell, and the sound stops by itself when you stop, because steps are its only trigger. Blocked against a wall means no step, so no sound: the spec's silence rule costs nothing.
- main.gd, first line of `explode()`: `Sfx.explode()`. Chain reactions just call it repeatedly; the pool absorbs the pile-up.
- main.gd, in `floater_died()`, before `queue_free()`: `Sfx.pop()`.
- main.gd, in `_on_player_died()`, first line: `Sfx.die()`.

If a sample feels wrong, regenerate it in jsfxr; iterations cost seconds. What you must not add is background music: the spec forbids it, the original lacked it, and the step metronome is the soundtrack.

Polling the autoload in `_process` is slightly wasteful and completely fine at this scale. The clean version is signals (`score_changed`, `bonus_ticked`), and writing those is your homework the day polling starts to bother you. Heart of a game engine, soul of a word processor.

Polish backlog, in rough order of impact per hour invested:

1. Art. Replace ColorRects with 16x16 sprites: Pixelorama is free, or use Kenney's CC0 packs. Eric walks in 4 directions (2 frames each is enough), floaters pulse, bricks crack.
2. Bomb pass: let the player walk off their own bomb cell but block re-entry. Already how M2 works; verify it feels right.
3. Corner assist: if the player holds a direction into a wall corner but the adjacent cell is open, nudge them around the corner. This is the single biggest "feel" improvement in Bomberman-likes, and it is 10 lines at arrival time.
4. Audio extras beyond spec v1.4: fuse tick, pickup chime, a BONUS-zero sting. The required sounds (two-note steps, explosion, floater pop, Eric death) are implemented in the M6 body. Still no background music, gameplay or menus; silence is a design choice, and the step metronome is the soundtrack.
5. Smarter floaters: replace line-of-sight chasing with `AStarGrid2D` pathfinding to the player every second. Concrete way to learn Godot's pathfinding without writing a renderer first.
6. Bomb kick, remote detonator, wall pass: the original powerups. Each is a small, well-bounded feature.
7. Screen shake on explosions: animate the Field node's position randomly for 0.2s. Cheap, disproportionate fun.
8. High score persistence: promoted into the M6 body above, requirement per spec v1.2.
9. Museum mode, every fourth stage: the game drops a bomb automatically each time you complete a step, the MSX "Bomb Auto Setting Stage". One boolean and one hook in `_on_arrived`, for maximum-authenticity chaos.
10. Full Speccy look: restrict yourself to the ZX Spectrum palette, black background, faceless floaters. Constraints do half of retro art direction for free.

---

## Post-M6: how the code is organized now

The milestones above build `main.gd` as one file, which is the right way to learn. The current codebase has since been refactored for readability: `main.gd` keeps the board state and grid helpers, and three static helper classes take over the rest:

```
scripts/
  main.gd           # coordinator: state, grid helpers, spawning, bonus, thin delegation wrappers
  level_builder.gd  # class_name LevelBuilder - level generation, board clearing
  combat.gd         # class_name Combat - blast propagation, chain reactions, brick destruction
  game_flow.gd      # class_name GameFlow - death, respawn, level clear, game over, items
  player.gd, floater.gd, bomb.gd, blast_tile.gd, hud.gd, game.gd, sfx.gd
```

Each helper is `extends RefCounted` with static functions whose first parameter is `main: Node`; `main.gd` keeps thin wrappers (`build_level()`, `explode()`, `floater_died()`, ...) so `player.gd`, `floater.gd` and `bomb.gd` never had to change. Two things worth knowing when reading the current code: game speed is controlled globally by `Engine.time_scale` in `game.gd::_ready()` (currently 0.75), and every function carries a short doc comment above it. See `docs/dependency-map.md` for the full function-by-function dependency map.

---

## Concept map: what each milestone taught you

- M0: editor basics, project settings, input actions, autoloads.
- M1: arrays, loops, `Vector2i`, random generation, defensive guards.
- M2: tweens, input polling, node lookups via groups.
- M3: timers, signals, dictionaries, and the unique joy of self-induced chain reactions.
- M4: scene instancing, enemy AI as weighted random choice, death and respawn flow.
- M5: game state machine, difficulty design, power-up caps and the per-stage reset rule.
- M6: UI, audio, pathfinding, persistence.

Reference documentation worth bookmarking: Godot's "Your first 2D game" and step-by-step tutorials on docs.godotengine.org use a nearly identical grid game (a Bomberman cousin for the exercises), the "Nodes and scenes" page, and the "Using TileMaps" page for when the ColorRects start embarrassing you.

License note: the mechanics are not copyrightable, but the name "Bomberman" and its art are Hudson Soft/Konami IP. You named it Eric and the Floaters, which was already the respectful move back in 1983, and as a private learning project you're fine either way. Ship nothing commercially with the original name or sprites.

## Changelog

- v1.0, November 25, 2026: initial guide, baseline against spec v1.0.
- v1.1, December 8, 2026: aligned with spec v1.2. Pixel-overlap contact death, four treasure bricks with one of each type, run caps (3 bombs, 5 power, 3 speed, 5 ERICS), mandatory high score persistence, gamepad-ready input map.
- v1.2, December 9, 2026: audio requirements per spec v1.3. Two-tone alternating step sound, silence while idle, no background music.
- v1.3, December 9, 2026: aligned with spec v1.4. Full sound set implemented in M6 (Sfx autoload, player pool, step toggle, explosion, floater pop, Eric death). Sound promoted from backlog to requirement; still no background music.
- v1.4, December 10, 2026: review pass. Removed the undefined `score(0)` call from `main._ready()`; `level_cleared()` now resets `player.bombs_alive` (live bombs are freed without `go_off()`, which permanently cost a bomb slot) and its flat score line is marked temporary until M6 banks the BONUS per spec §6; BONUS reaching zero now forces every live floater red per spec §6 (`force_red()` added to floater.gd); mood escalation quickens per stage per spec §8; title screen shows the BONUS POINTS table, controls list and HIGH SCORE per spec §4; the exit door lights up when unlocked; Space pinned to `ui_accept`; scene-tree labels renamed to match hud.gd (Bonus/Stage/Erics/Message/Title); `hud.gd` and `sfx.gd` added to the folder layout.
- v1.5, December 11, 2026: verified against Godot 4.8 with a headless full-loop run (title → stage clear → stage 2, no errors). Fixes from that run: renamed `owner`→`placer` and `hidden`→`buried` (native Node2D members in 4.8), explicit type annotations where `:=` cannot infer from a Variant (`cell + dir`, `main.line_to_player()`, `player.cell`), `main.gd` now assigns `main` to the player and to every spawned bomb/floater/blast tile directly (children's `@onready` run before `main` joins the group, so the group lookup was always null), `_on_player_died()` ignores repeat deaths from a single blast (cell check + arrival callback could both fire), and `start_bonus()` frees the previous stage's timer instead of stacking one per level. M0 now points at Godot 4.8.
- v1.6, December 11, 2026: display fix. `window/dpi/allow_hidpi=false` added to M0 — on HiDPI screens the OS content scale stacked on top of the 4x stretch scale, making text oversized and cropping the 240x224 screen. Window override 960x896 (4x) confirmed as the correct presentation.
- v1.7, December 11, 2026: window auto-fit. The hardcoded 960x896 window override is gone; `game.gd` now measures the real screen at startup, picks the largest integer scale that fits 240x224 (1920x1200 → 5x, a centered 1200x1120 window), sets `content_scale_factor` to match and centers the window, with stretch scale 1.0 and `allow_hidpi=false` so no extra scaling stacks. Fixes oversized text and a cropped screen on large or HiDPI displays.
- v1.8, December 11, 2026: reverted the runtime window auto-fit — resizing the window/`content_scale_factor` from game code fights the editor's embedded F5 view and made text bigger, not smaller. M0 now pins a 1:1 240x224 window (override 240x224, stretch scale 1.0, `allow_hidpi=false`), with a note to run the project in its own window (▶ dropdown → "Run Project in a New Window") or as a standalone export for exact sizing; integer upscaling (2x/4x) must raise the window override and stretch scale together.
- v1.9, December 11, 2026: placeholder visuals made visible. Eric renders as a black 16x16 ColorRect (added in `player.gd._ready()` — previously he had no graphic at all) and bombs render green (`Color(0.1, 0.8, 0.2)` in `bomb.gd`) instead of near-black. Verified at runtime; swap for real sprites in polish backlog item 1.
- v1.10, December 28, 2026: tracks spec v1.5. Power-ups now reset at every stage clear — `player.gd` gained `START_MAX_BOMBS`/`START_POWER`/`START_SPEED_LEVEL` constants (M2 listing), `level_cleared()` resets to them (M5 listing), and the bomb/power/speed caps are per stage while ERICS stay per run. Listings synced with the current code: bomb-on-start fix (`_just_entered_playing` in `player.gd::_physics_process`, M2), Eric's black placeholder sprite (M2) and the green bomb (M3) now appear in the listings, `Engine.time_scale = 0.75` documented in `game.gd::_ready()` (M0), the `hud.gd` listing gained the null guard and HighScoreLabel (M6), and the title-screen instructions no longer add BonusTableLabel (removed from the game). Added the Post-M6 section describing the `main.gd` refactor into LevelBuilder/Combat/GameFlow, with a pointer to `docs/dependency-map.md`.