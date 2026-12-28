# combat.gd - blast propagation, chain reactions, brick destruction.
# Static helper: all state lives in main.gd, passed in as `main`.
class_name Combat
extends RefCounted

const BlastTileScene := preload("res://scenes/blast_tile.tscn")


# Detonate a bomb at origin: compute blast cells, draw flames, resolve hits.
static func explode(main: Node, origin: Vector2i, power: int) -> void:
	Sfx.explode()
	for c in blast_cells(main, origin, power):
		add_blast_tile(main, c)
	check_hazards(main)


# All cells hit by a blast: expands power cells in 4 directions. Walls block;
# bricks block after being destroyed; other bombs chain-detonate.
static func blast_cells(main: Node, origin: Vector2i, power: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [origin]
	for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var p := origin
		for i in power:
			p += dir
			var k: int = main.kind_at(p)
			if k == main.Kind.WALL: break
			cells.append(p)
			if k == main.Kind.BRICK:
				destroy_brick(main, p)
				break
			if main.bombs.has(p):
				main.bombs[p].chain()   # recursion in disguise: chain reactions
				break
	return cells


# Register and draw a flame tile on cell c (no-op if already burning).
static func add_blast_tile(main: Node, c: Vector2i) -> void:
	if main.blasts.has(c): return
	var bt := BlastTileScene.instantiate()
	bt.cell = c
	bt.main = main
	main.blasts[c] = bt
	main.blasts_node.add_child(bt)


# Forget the flame on cell c (called by blast_tile.gd when it fades).
static func remove_blast(main: Node, c: Vector2i) -> void:
	main.blasts.erase(c)


# Turn a brick cell to EMPTY, free its graphic, score 10, reveal what was buried.
static func destroy_brick(main: Node, c: Vector2i) -> void:
	if main.kind_at(c) != main.Kind.BRICK: return
	main.grid[c.y][c.x] = main.Kind.EMPTY
	if main.bricks_gfx.has(c):
		main.bricks_gfx[c].queue_free()
		main.bricks_gfx.erase(c)
	Game.score += 10
	reveal_hidden(main, c)


# Show what a destroyed brick was hiding: the exit door or a treasure item.
static func reveal_hidden(main: Node, c: Vector2i) -> void:
	if not main.buried.has(c): return
	var what: String = main.buried[c]
	main.buried.erase(c)
	if what == "exit":
		main.grid[c.y][c.x] = main.Kind.EXIT
		main.exit_gfx = main.make_rect(c, Color(0.05, 0.05, 0.15))   # the door, inert until unlocked
		main.board.add_child(main.exit_gfx)
	else:
		# A treasure lies on the floor until Eric walks over it.
		main.items[c] = what
		var r: ColorRect = main.make_rect(c, Color(0.9, 0.85, 0.2))
		main.items_node.add_child(r)
		main.items_gfx[c] = r


# Kill the player and any floater standing in a live blast.
static func check_hazards(main: Node) -> void:
	if main.state != "playing": return
	var p = main.get_tree().get_first_node_in_group("player")
	if p and main.is_blast(p.cell):
		p.death()
	for f in main.get_tree().get_nodes_in_group("floaters"):
		if main.is_blast(f.cell):
			f.destroy()
