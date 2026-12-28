# level_builder.gd - grid generation, brick placement, exit/treasure hiding.
# Static helper: all state lives in main.gd, passed in as `main`.
class_name LevelBuilder
extends RefCounted

# Brick density tunables and treasure count.
const FILL_BASE := 0.40       # brick density on level 1
const FILL_STEP := 0.03       # extra density per level
const FILL_MAX := 0.75
const TREASURES_PER_LEVEL := 4   # one brick per treasure type


# Generate a full level: walls, bricks, hidden exit and treasures, then spawn floaters.
static func build_level(main: Node) -> void:
	clear_board(main)
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# 1) Walls: the border plus the classic pillar pattern.
	main.grid = []
	for y in Game.ROWS:
		var row := []
		for x in Game.COLS:
			var kind = main.Kind.EMPTY
			if x % 2 == 0 and y % 2 == 0:
				kind = main.Kind.WALL
			row.append(kind)
		main.grid.append(row)

	# 2) Bricks: density grows with the level.
	var fill := minf(FILL_BASE + FILL_STEP * (Game.level - 1), FILL_MAX)
	var brick_cells: Array[Vector2i] = []
	for y in Game.ROWS:
		for x in Game.COLS:
			var c := Vector2i(x, y)
			if main.kind_at(c) != main.Kind.EMPTY: continue
			if main.in_spawn_corner(c): continue
			if rng.randf() < fill:
				main.grid[y][x] = main.Kind.BRICK
				brick_cells.append(c)

	# 3) Guarantee the spawn corner is survivable: an L of three free cells.
	for c in [Vector2i(1, Game.ROWS - 2), Vector2i(2, Game.ROWS - 2), Vector2i(1, Game.ROWS - 3)]:
		main.grid[c.y][c.x] = main.Kind.EMPTY
		brick_cells.erase(c)

	# Corner case, literally: a level with almost no bricks. Regenerate.
	if brick_cells.size() < 6:
		build_level(main)
		return

	# 4) Hide the exit under the brick farthest from spawn.
	brick_cells.sort_custom(func(a, b):
		return main.manhattan(a, main.PLAYER_SPAWN) > main.manhattan(b, main.PLAYER_SPAWN))
	main.exit_cell = brick_cells[0]
	main.buried[main.exit_cell] = "exit"

	# 5) Hide one treasure of each type under four random other bricks.
	var types := ["bomb", "power", "speed", "life"]
	types.shuffle()
	for i in mini(TREASURES_PER_LEVEL, brick_cells.size() - 1):
		var c := brick_cells[1 + i]   # index 0 is the exit brick
		main.buried[c] = types[i]

	# 6) Draw everything and spawn floaters.
	for y in Game.ROWS:
		for x in Game.COLS:
			var c := Vector2i(x, y)
			if main.kind_at(c) == main.Kind.WALL:
				main.board.add_child(main.make_rect(c, Color(0.25, 0.25, 0.35)))
			elif main.kind_at(c) == main.Kind.BRICK:
				var r: ColorRect = main.make_rect(c, Color(0.8, 0.45, 0.15))
				main.board.add_child(r)
				main.bricks_gfx[c] = r

	main.ui.get_node("MessageLabel").hide()
	main.spawn_floaters()
	main.exit_open = false
	main.state = "playing"
	main.start_bonus()


# Wipe all board state and free every board node except the player.
static func clear_board(main: Node) -> void:
	main.bombs.clear()
	main.blasts.clear()
	main.items.clear()
	main.buried.clear()
	main.bricks_gfx.clear()
	main.exit_gfx = null
	for child in main.board.get_children(): child.queue_free()
	for child in main.items_node.get_children(): child.queue_free()
	for child in main.blasts_node.get_children(): child.queue_free()
	for child in main.entities.get_children():
		if child != main.player: child.queue_free()
	main.items_gfx.clear()
