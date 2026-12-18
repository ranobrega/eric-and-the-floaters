# main.gd - owns the board, the rules and the entities.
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

var grid: Array = []              # grid[y][x] -> Kind
var bricks_gfx: Dictionary = {}   # Vector2i -> ColorRect
var buried: Dictionary = {}       # Vector2i -> "exit" | "bomb" | "power" | "speed" | "life" (named "buried": Node2D has a native "hidden" member in 4.8)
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

@onready var board: Node2D = $Field/Board
@onready var items_node: Node2D = $Field/Items
@onready var blasts_node: Node2D = $Field/Blasts
@onready var entities: Node2D = $Field/Entities
@onready var player = $Field/Entities/Player
@onready var ui: CanvasLayer = $UI

func _ready() -> void:
	add_to_group("main")
	player.main = self   # children's @onready run before ours; hand them the reference directly
	player.died.connect(_on_player_died)
	show_title()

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

func make_rect(c: Vector2i, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = Game.cell_topleft(c)
	r.size = Vector2(Game.CELL, Game.CELL)
	r.color = color
	return r

# ---------- title / flow ----------

func show_title() -> void:
	state = "title"
	ui.get_node("TitleLabel").show()
	ui.get_node("BonusTableLabel").show()
	ui.get_node("ControlsLabel").show()
	ui.get_node("HighScoreLabel").show()
	ui.get_node("MessageLabel").hide()

func start_game() -> void:
	ui.get_node("TitleLabel").hide()
	ui.get_node("BonusTableLabel").hide()
	ui.get_node("ControlsLabel").hide()
	ui.get_node("HighScoreLabel").hide()
	build_level()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept"): return
	if state == "title":
		start_game()
	elif state == "over":
		Game.reset_run()
		get_tree().reload_current_scene()

# ---------- level generation ----------

func build_level() -> void:
	clear_board()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# 1) Walls: the border plus the classic pillar pattern.
	grid = []
	for y in Game.ROWS:
		var row := []
		for x in Game.COLS:
			var kind = Kind.EMPTY
			if x % 2 == 0 and y % 2 == 0:
				kind = Kind.WALL
			row.append(kind)
		grid.append(row)

	# 2) Bricks: density grows with the level.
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

	ui.get_node("MessageLabel").hide()
	spawn_floaters()
	exit_open = false
	state = "playing"
	start_bonus()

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
	items_gfx.clear()

# ---------- bombs and blasts ----------

func register_bomb(b) -> void:
	b.main = self
	bombs[b.cell] = b
	entities.add_child(b)

func remove_bomb(c: Vector2i) -> void:
	bombs.erase(c)

func explode(origin: Vector2i, power: int) -> void:
	Sfx.explode()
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

# ---------- floaters and death ----------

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
	Sfx.pop()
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
	Sfx.die()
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
	Game.save_high_score()
	var msg := ui.get_node("MessageLabel")
	msg.text = "GAME OVER - PRESS ENTER"
	msg.show()

# ---------- items and progression ----------

func apply_item(what: String, c: Vector2i) -> void:
	items.erase(c)
	if items_gfx.has(c):
		items_gfx[c].queue_free()
		items_gfx.erase(c)
	Game.score += 500
	match what:
		"bomb":
			player.max_bombs = mini(player.max_bombs + 1, 3)       # run cap: 3
		"power":
			player.power = mini(player.power + 1, 5)               # run cap: 5
		"speed":
			player.speed_level = mini(player.speed_level + 1, 3)   # run cap: 3
		"life":
			Game.lives = mini(Game.lives + 1, 5)                   # run cap: 5 ERICS

func level_cleared() -> void:
	state = "clear"
	Game.score += bonus   # spec §6: bank the remaining BONUS on stage clear
	var msg := ui.get_node("MessageLabel")
	msg.text = "STAGE CLEAR"
	msg.show()
	await get_tree().create_timer(1.0).timeout
	Game.level += 1
	player.cell = player.SPAWN
	player.position = Game.cell_center(player.SPAWN)
	player.bombs_alive = 0   # clear_board() frees live bombs without go_off(); keep the counter honest
	# upgrades (bombs, power, speed) carry over: the classic mercy
	build_level()

# ---------- bonus stopwatch ----------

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
