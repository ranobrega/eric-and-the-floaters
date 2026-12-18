# blast_tile.gd
extends Node2D

const LIFETIME := 0.45

var cell: Vector2i

var main: Node   # assigned by main.gd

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
