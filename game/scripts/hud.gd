# hud.gd - attached to the UI CanvasLayer. Original vocabulary: STAGE, ERICS.
extends CanvasLayer

# Refresh all HUD labels every frame from Game and main state.
func _process(_delta: float) -> void:
	var main := get_tree().get_first_node_in_group("main")
	if main == null: return
	$ScoreLabel.text = "SCORE: %06d" % Game.score
	$BonusLabel.text = "BONUS: %05d" % main.bonus
	$StageLabel.text = "STAGE: %d" % Game.level
	$EricsLabel.text = "ERICS: %d" % Game.lives
	$HighScoreLabel.text = "HIGH SCORE: %06d" % Game.high_score
