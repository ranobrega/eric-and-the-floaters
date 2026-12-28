# sfx.gd - autoload registered as "Sfx"
extends Node

# The five sound effects.
const STEP_HIGH := preload("res://assets/sfx/step_high.wav")
const STEP_LOW := preload("res://assets/sfx/step_low.wav")
const EXPLOSION := preload("res://assets/sfx/explosion.wav")
const POP := preload("res://assets/sfx/pop.wav")
const DEATH := preload("res://assets/sfx/death.wav")

# 8-channel pool so overlapping sounds don't cut each other off; _step_high alternates footsteps.
var _step_high := false
var _pool: Array[AudioStreamPlayer] = []

# Build the player pool.
func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

# Play on any free channel; if all are busy, steal channel 0.
func _play(stream: AudioStream) -> void:
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	_pool[0].stream = stream   # pool full: the oldest sound loses
	_pool[0].play()

# Alternating two-tone footstep.
func step() -> void:
	_step_high = not _step_high
	_play(STEP_HIGH if _step_high else STEP_LOW)

# Explosion sound.
func explode() -> void:
	_play(EXPLOSION)

# Floater pop sound.
func pop() -> void:
	_play(POP)

# Eric death sound.
func die() -> void:
	_play(DEATH)
