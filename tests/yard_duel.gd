extends Node
## Drive the standalone duel using the same input map as the gym.
func _ready() -> void:
	GameState.reset()
	if "muscular" in OS.get_cmdline_user_args():
		GameState.physique = "Muscular"
	var court := preload("res://scenes/yard/duel.tscn").instantiate()
	add_child(court)
	court._rng.seed = 335
	var last := -1
	var tick := 0
	var trip := 0
	var defended := false
	var clip := "clip" in OS.get_cmdline_user_args()
	for frame in 7200:
		await get_tree().physics_frame
		if last != court._phase:
			last = court._phase
			print(frame, " phase ",last," defend ",court.defending," score ",court._team_score," ",court._opp_score)
			tick = 0
			if last == court.Phase.LIVE:
				trip += 1
			if last == court.Phase.FINAL:
				break
		if clip and trip >= 3 and last == court.Phase.DEAD and tick > 36:
			break
		tick += 1
		var keys := []
		if last == court.Phase.LIVE:
			if court.defending:
				defended = true
				var diff: Vector3 = court.king.position - court.eleven.position
				if diff.x > 0.35: keys.append("move_right")
				if diff.x < -0.35: keys.append("move_left")
				if diff.z < 0.77: keys.append("move_up")
				if diff.z > 1.25: keys.append("move_down")
				if tick == 55: keys.append("shoot")
			else:
				if tick < 38: keys.append("move_right" if trip%4==1 else "move_left")
				var shoot_at := 60 if trip%4 == 3 else 102
				if tick >= 28 and tick < shoot_at: keys.append_array(["move_up","sprint"])
				if tick >= shoot_at and (not court._charging or court._meter_pos < 0.724): keys.append("shoot")
		for k in ["move_up","move_down","move_right","move_left","sprint","shoot"]:
			if k in keys: Input.action_press(k)
			elif Input.is_action_pressed(k): Input.action_release(k)
	var finished: bool = court._phase == court.Phase.FINAL and maxi(court._team_score,court._opp_score) >= court.TARGET
	get_tree().quit(0 if defended and court._all.size()==2 and (finished or clip) else 1)
