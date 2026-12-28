# game.gd - autoload registered as "Game"
extends Node

const COLS := 15
const ROWS := 13
const CELL := 16   # pixels per cell
const HUD := 16    # HUD strip height

const SAVE_PATH := "user://eric.save"

var level := 1
var score := 0
var lives := 3
var high_score := 0

func _ready() -> void:
	Engine.time_scale = 0.75
	load_high_score()

func reset_run() -> void:
	level = 1
	score = 0
	lives = 3
	load_high_score()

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

func cell_center(c: Vector2i) -> Vector2:
	# Pixel position of the center of a cell, local to the Field node.
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)

func cell_topleft(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL)
