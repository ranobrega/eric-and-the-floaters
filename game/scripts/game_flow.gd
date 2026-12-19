# game_flow.gd - death, respawn, level clear, game over, scoring, items.
# Static helper: all state lives in main.gd, passed in as `main`.
class_name GameFlow
extends RefCounted


static func floater_died(main: Node, f: Node) -> void:
	if main.state != "playing": return
	main.floaters_alive -= 1
	Game.score += f.points()   # 30/80/130/180: angry floaters pay better
	Sfx.pop()
	f.queue_free()
	if main.floaters_alive <= 0:
		main.exit_open = true   # door unlocked: the level goal now exists
		if is_instance_valid(main.exit_gfx):
			main.exit_gfx.color = Color(0.2, 0.9, 0.4)   # lit: the way out is open


static func player_arrived(main: Node, c: Vector2i) -> void:
	if main.items.has(c):
		apply_item(main, main.items[c], c)
	if main.is_blast(c):
		main.player.death()
	elif c == main.exit_cell and main.exit_open:
		level_cleared(main)


static func on_player_died(main: Node) -> void:
	if main.state == "dying" or main.state == "over": return   # a blast can hit twice; die once
	Sfx.die()
	main.state = "dying"
	Game.lives -= 1
	await main.get_tree().create_timer(1.0).timeout
	if Game.lives <= 0:
		game_over(main)
	else:
		respawn_player(main)


static func respawn_player(main: Node) -> void:
	main.player.cell = main.player.SPAWN
	main.player.position = Game.cell_center(main.player.SPAWN)
	main.player.invincible = true
	main.player.show()
	var tw := main.create_tween().set_loops(10)
	tw.tween_property(main.player, "modulate:a", 0.2, 0.1)
	tw.tween_property(main.player, "modulate:a", 1.0, 0.1)
	await tw.finished
	main.player.invincible = false
	main.state = "playing"


static func game_over(main: Node) -> void:
	main.state = "over"
	Game.save_high_score()
	var msg: Label = main.ui.get_node("MessageLabel")
	msg.text = "GAME OVER - PRESS ENTER"
	msg.show()


static func apply_item(main: Node, what: String, c: Vector2i) -> void:
	main.items.erase(c)
	if main.items_gfx.has(c):
		main.items_gfx[c].queue_free()
		main.items_gfx.erase(c)
	Game.score += 500
	match what:
		"bomb":
			main.player.max_bombs = mini(main.player.max_bombs + 1, 3)       # run cap: 3
		"power":
			main.player.power = mini(main.player.power + 1, 5)               # run cap: 5
		"speed":
			main.player.speed_level = mini(main.player.speed_level + 1, 3)   # run cap: 3
		"life":
			Game.lives = mini(Game.lives + 1, 5)                             # run cap: 5 ERICS


static func level_cleared(main: Node) -> void:
	main.state = "clear"
	Game.score += main.bonus   # spec §6: bank the remaining BONUS on stage clear
	var msg: Label = main.ui.get_node("MessageLabel")
	msg.text = "STAGE CLEAR"
	msg.show()
	await main.get_tree().create_timer(1.0).timeout
	Game.level += 1
	main.player.cell = main.player.SPAWN
	main.player.position = Game.cell_center(main.player.SPAWN)
	main.player.bombs_alive = 0   # clear_board() frees live bombs without go_off(); keep the counter honest
	# upgrades (bombs, power, speed) carry over: the classic mercy
	LevelBuilder.build_level(main)
