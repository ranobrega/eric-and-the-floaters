# main.gd - owns the board state and coordinates. Delegates to:
#   LevelBuilder (level generation), Combat (blasts), GameFlow (death/progression).
extends Node2D

# Cell contents of the board grid.
enum Kind { EMPTY, WALL, BRICK, EXIT }

const PLAYER_SPAWN := Vector2i(1, Game.ROWS - 2)

const BombScene := preload("res://scenes/bomb.tscn")
const FloaterScene := preload("res://scenes/floater.tscn")

# Board and run state. Dictionaries are keyed by Vector2i cell.
var grid: Array = []              # grid[y][x] -> Kind
var bricks_gfx: Dictionary = {}   # Vector2i -> ColorRect
var buried: Dictionary = {}       # Vector2i -> "exit" | "bomb" | "power" | "speed" | "life"
var items: Dictionary = {}        # Vector2i -> item id (revealed, waiting for pickup)
var items_gfx: Dictionary = {}    # Vector2i -> ColorRect
var bombs: Dictionary = {}        # Vector2i -> Bomb
var blasts: Dictionary = {}       # Vector2i -> BlastTile
var exit_cell := Vector2i(-1, -1)
var exit_open := false
var exit_gfx: ColorRect
var floaters_alive := 0
var state := "title"              # "title" | "playing" | "dying" | "clear" | "over"
var bonus := 1000
var bonus_timer: Timer

# Scene tree references.
@onready var board: Node2D = $Field/Board
@onready var items_node: Node2D = $Field/Items
@onready var blasts_node: Node2D = $Field/Blasts
@onready var entities: Node2D = $Field/Entities
@onready var player = $Field/Entities/Player
@onready var ui: CanvasLayer = $UI

# Wire up the player reference and death signal, then show the title screen.
func _ready() -> void:
	add_to_group("main")
	player.main = self   # children's @onready run before ours; hand them the reference directly
	player.died.connect(_on_player_died)
	show_title()

# ---------- helpers (used by all modules) ----------

# Cell kind at c; anything off the board counts as WALL.
func kind_at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= Game.COLS or c.y >= Game.ROWS:
		return Kind.WALL   # outside the board counts as wall
	return grid[c.y][c.x]

# True if a player or floater may enter this cell.
func is_walkable(c: Vector2i) -> bool:
	var k := kind_at(c)
	return k == Kind.EMPTY or k == Kind.EXIT

# True if a live blast flame occupies this cell.
func is_blast(c: Vector2i) -> bool:
	return blasts.has(c)

# True if a bomb sits on this cell.
func has_bomb(c: Vector2i) -> bool:
	return bombs.has(c)

# Build a CELL-sized ColorRect at cell c (caller adds it to the tree).
func make_rect(c: Vector2i, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = Game.cell_topleft(c)
	r.size = Vector2(Game.CELL, Game.CELL)
	r.color = color
	return r

# Grid distance between two cells (no diagonals).
func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

# True if c is the spawn cell or a neighbour; the corner is kept brick-free.
func in_spawn_corner(c: Vector2i) -> bool:
	return manhattan(c, PLAYER_SPAWN) <= 1

# ---------- title / flow ----------

# Enter "title" state and show the title screen labels.
func show_title() -> void:
	state = "title"
	ui.get_node("TitleLabel").show()
	ui.get_node("ControlsLabel").show()
	ui.get_node("HighScoreLabel").show()
	ui.get_node("MessageLabel").hide()

# Leave the title screen and build the first level.
func start_game() -> void:
	ui.get_node("TitleLabel").hide()
	ui.get_node("ControlsLabel").hide()
	ui.get_node("HighScoreLabel").hide()
	build_level()

# SPACE/ENTER: start the game from title, restart after game over.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept"): return
	if state == "title":
		start_game()
	elif state == "over":
		Game.reset_run()
		get_tree().reload_current_scene()

# ---------- bombs: registration (called by player.gd / bomb.gd) ----------

# Called by player.gd on drop: track the bomb and add it to the tree.
func register_bomb(b) -> void:
	b.main = self
	bombs[b.cell] = b
	entities.add_child(b)

# Called by bomb.gd on explode: stop tracking the cell.
func remove_bomb(c: Vector2i) -> void:
	bombs.erase(c)

# ---------- floaters: spawning and line-of-sight ----------

# Place this level's floaters on random walkable cells, away from spawn.
func spawn_floaters() -> void:
	var count := 2 + int((Game.level - 1) / 2.0)
	count = mini(count, 8)               # more floaters per stage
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

# Returns the step direction toward the player if aligned on the same row/column
# with a clear path (no walls/bricks in between), else Vector2i.ZERO.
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

# ---------- bonus stopwatch ----------

# Start the 1000-point bonus countdown; at zero every live floater turns red.
func start_bonus() -> void:
	if is_instance_valid(bonus_timer):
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

# ---------- delegation wrappers (preserve external interface) ----------

# Delegate to LevelBuilder (level generation).
func build_level() -> void:
	LevelBuilder.build_level(self)

# Delegate to Combat (blast propagation).
func explode(origin: Vector2i, power: int) -> void:
	Combat.explode(self, origin, power)

# Delegate to Combat (blast cleanup).
func remove_blast(c: Vector2i) -> void:
	Combat.remove_blast(self, c)

# Delegate to GameFlow (floater death scoring).
func floater_died(f) -> void:
	GameFlow.floater_died(self, f)

# Delegate to GameFlow (player step resolution).
func player_arrived(c: Vector2i) -> void:
	GameFlow.player_arrived(self, c)

# Delegate to GameFlow (player death handling).
func _on_player_died() -> void:
	GameFlow.on_player_died(self)
