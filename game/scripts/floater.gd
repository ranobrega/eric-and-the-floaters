# floater.gd - moods, not dice: the color is the danger and the payout.
extends Node2D

# Mood ladder: color = danger = payout. Escalates over time (see _escalate).
const MOOD_COLORS := [
	Color(0.95, 0.85, 0.2),   # 0 yellow   - calm,     30 pts
	Color(0.3, 0.7, 1.0),     # 1 sky blue - cruising, 80 pts
	Color(1.0, 0.5, 0.8),     # 2 pink     - worried,  130 pts
	Color(0.9, 0.15, 0.1),    # 3 red      - hunting,  180 pts
]

# Per-floater state; chase_chance and move_time are set by main on spawn.
var cell: Vector2i
var facing := Vector2i.ZERO
var moving := false
var chase_chance := 0.15     # set by main on spawn
var move_time := 0.22        # set by main on spawn
var mood := 0
var visual: ColorRect
var anger: Timer

var main: Node   # assigned by main.gd (children's @onready run before main joins the group)

# Join the "floaters" group, draw the mood-colored square, start the anger timer.
func _ready() -> void:
	add_to_group("floaters")
	position = Game.cell_center(cell)
	visual = ColorRect.new()
	visual.position = Vector2(-8, -8)
	visual.size = Vector2(16, 16)
	visual.color = MOOD_COLORS[mood]
	add_child(visual)
	anger = Timer.new()
	anger.wait_time = randf_range(3.0, 8.0) / (1.0 + 0.15 * (Game.level - 1))   # spec §8: escalation quickens per stage
	add_child(anger)
	anger.timeout.connect(_escalate)
	anger.start()

# Per-frame: contact-kill the player on pixel overlap, else choose a direction and step.
func _physics_process(_delta: float) -> void:
	if main.state != "playing": return
	# Contact death, faithful to 1983: pixel overlap, mid-move pass-throughs included.
	var p := get_tree().get_first_node_in_group("player")
	if p and position.distance_to(p.position) < Game.CELL * 0.75:
		p.death()
		return
	if moving: return
	choose_direction()
	if facing == Vector2i.ZERO: return
	try_step(facing)

# Pick the next step: red moods always chase; others chase with chase_chance,
# keep momentum, or wander randomly.
func choose_direction() -> void:
	var options: Array[Vector2i] = []
	for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var t: Vector2i = cell + dir
		if main.is_walkable(t) and not main.has_bomb(t):
			options.append(dir)
	if options.is_empty():
		facing = Vector2i.ZERO   # entombed by bricks. The wall always wins.
		return
	if mood == 3:
		var to_player: Vector2i = main.line_to_player(cell)
		if to_player in options:
			facing = to_player
			return   # red ones commit. that is the whole personality.
	if facing in options and randf() < 0.55:
		return   # momentum: floaters look less nervous when they commit
	var to_player: Vector2i = main.line_to_player(cell)
	if to_player in options and randf() < chase_chance:
		facing = to_player
	else:
		facing = options.pick_random()

# Commit to a step; the tween moves the sprite to the next cell.
func try_step(dir: Vector2i) -> void:
	cell = cell + dir
	moving = true
	var tw := create_tween()
	tw.tween_property(self, "position", Game.cell_center(cell), move_time)
	tw.finished.connect(_arrived)

# Step finished: die if a blast is burning on this cell.
func _arrived() -> void:
	moving = false
	if main.is_blast(cell):
		destroy()

# Anger timer fired: one mood up, faster movement, restart the timer.
func _escalate() -> void:
	if mood < 3:
		mood += 1
		visual.color = MOOD_COLORS[mood]
		move_time = maxf(move_time * 0.85, 0.12)   # anger makes you quicker
		anger.wait_time = randf_range(3.0, 8.0) / (1.0 + 0.15 * (Game.level - 1))   # spec §8: faster on later stages

# BONUS hit zero: jump straight to red mood; every floater hunts.
func force_red() -> void:
	# spec §6: BONUS reaching zero turns every live floater red at once.
	move_time = maxf(move_time * pow(0.85, 3 - mood), 0.12)
	mood = 3
	visual.color = MOOD_COLORS[mood]

# Score payout for the current mood.
func points() -> int:
	return [30, 80, 130, 180][mood]

# Report death to main (called on blast contact).
func destroy() -> void:
	main.floater_died(self)
