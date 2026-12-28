# player.gd - Eric. Grid-tween movement; the tween is the animation.
extends Node2D

# Emitted when Eric dies (blast or floater contact); main handles the rest.
signal died

# Movement tuning, spawn cell, and the stats Eric starts each level with.
const BASE_MOVE_TIME := 0.16       # seconds per cell, affects game feel
const SPAWN := Vector2i(1, Game.ROWS - 2)
const START_MAX_BOMBS := 1
const START_POWER := 2             # blast arm length; the minimum radius
const START_SPEED_LEVEL := 0

# Eric's run state. Power-ups reset to the START_* values at every level clear.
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

# Join the "player" group, place at spawn, draw the placeholder sprite.
func _ready() -> void:
	add_to_group("player")
	cell = SPAWN
	position = Game.cell_center(cell)
	var sprite := ColorRect.new()
	sprite.position = Vector2(-8, -8)
	sprite.size = Vector2(16, 16)
	sprite.color = Color(0, 0, 0)   # ERIC placeholder: a black block until real art lands
	add_child(sprite)

# Per-frame: movement input, then bomb drops (guarded on the first playing frame).
func _physics_process(_delta: float) -> void:
	if main.state != "playing":
		_just_entered_playing = true
		return
	if not moving:
		var dir := read_input()
		if dir != Vector2i.ZERO:
			facing = dir
			try_step(dir)
	# Skip bomb input on the first frame of "playing" — the SPACE that started the game
	# is still held and would otherwise drop a bomb immediately.
	if _just_entered_playing:
		_just_entered_playing = false
	elif Input.is_action_just_pressed("drop_bomb"):
		drop_bomb()

# The currently held direction key as a unit vector, or ZERO.
func read_input() -> Vector2i:
	if Input.is_action_pressed("move_up"): return Vector2i.UP
	if Input.is_action_pressed("move_down"): return Vector2i.DOWN
	if Input.is_action_pressed("move_left"): return Vector2i.LEFT
	if Input.is_action_pressed("move_right"): return Vector2i.RIGHT
	return Vector2i.ZERO

# Move one cell if walkable and bomb-free; the tween is the animation.
func try_step(dir: Vector2i) -> void:
	var target := cell + dir
	if not main.is_walkable(target): return
	if main.has_bomb(target): return   # you can stand ON your bomb, not walk back into it
	cell = target
	moving = true
	Sfx.step()
	var delay := BASE_MOVE_TIME * pow(0.88, speed_level)
	var tw := create_tween()
	tw.tween_property(self, "position", Game.cell_center(cell), delay)
	tw.finished.connect(_on_arrived)

# Step finished: notify main so item/blast/exit on the cell can resolve.
func _on_arrived() -> void:
	moving = false
	main.player_arrived(cell)

# Place a bomb at the current cell if under the max_bombs cap.
func drop_bomb() -> void:
	if bombs_alive >= max_bombs: return
	if main.has_bomb(cell): return
	bombs_alive += 1
	var b := preload("res://scenes/bomb.tscn").instantiate()
	b.cell = cell
	b.power = power
	b.placer = self
	main.register_bomb(b)

# Die unless invincible; emits died for main to handle.
func death() -> void:
	if invincible: return
	died.emit()
