# game.gd - autoload registered as "Game"
extends Node

# Board metrics: the field is COLS x ROWS cells of CELL pixels, plus a HUD strip.
const COLS := 15
const ROWS := 13
const CELL := 16   # pixels per cell
const HUD := 16    # HUD strip height

const SAVE_PATH := "user://eric.save"

# Run state, shared everywhere via the Game autoload.
var level := 1
var score := 0
var lives := 3
var high_score := 0

# Slow the game down globally and load the persisted high score.
func _ready() -> void:
	Engine.time_scale = 0.75
	load_high_score()

# Back to level 1, score 0, 3 lives (called on restart after game over).
func reset_run() -> void:
	level = 1
	score = 0
	lives = 3
	load_high_score()

# Read the high score from disk, if a save file exists.
func load_high_score() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f:
		high_score = f.get_var()
		f.close()

# Persist the high score if the current run beat it.
func save_high_score() -> void:
	if score > high_score:
		high_score = score
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_var(high_score)
		f.close()

func cell_center(c: Vector2i) -> Vector2:
	# Pixel position of the center of a cell, local to the Field node.
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)

# Pixel position of the top-left corner of a cell.
func cell_topleft(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL)
