# bomb.gd - a dropped bomb: fuse timer, explosion, chain reactions.
extends Node2D

const FUSE := 2.2   # seconds

# Set by the dropper before entering the tree; main assigned on registration.
var cell: Vector2i
var power := 2
var placer: Node   # named "placer": Node2D already has a native "owner" member in 4.8
var triggered := false

var main: Node   # assigned by main.gd

# Draw the bomb and start the fuse timer.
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

# Fuse ended (or chained): unregister, explode, refund the placer's bomb slot.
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
