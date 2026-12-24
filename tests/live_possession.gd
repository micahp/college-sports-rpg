extends Node
## Real controller actions. No pose, clock, position or outcome assignments.
func _ready() -> void:
	GameState.reset()
	GameState.look_id = "look_a"
	var court := preload("res://scenes/court/court_game.tscn").instantiate()
	add_child(court)
	court._rng.seed = 117
	var side := Camera3D.new()
	add_child(side)
	side.fov = 45.0
	var live := 0
	var last := -1
	var release := 0
	for frame in 510:
		await get_tree().physics_frame
		if court._phase != last:
			last = court._phase
			print(frame," phase ",last," ",court._user.position)
		if court._phase == court.Phase.LIVE:
			live += 1
			match live:
				1: Input.action_press("move_right")
				5: Input.action_press("pick")
				8: Input.action_release("pick")
				27: Input.action_press("move_up")
				47: Input.action_release("move_right")
				71:
					Input.action_release("move_up")
					Input.action_press("shoot")
			if court._charging and court._meter_pos>=.727:
				Input.action_release("shoot")
				release = frame
		# Optional replay lens. The same game runs with either camera.
		if OS.get_cmdline_user_args().has("cut"):
			side.current = frame>=176 and frame<308
			if frame==308:
				court._camera.current = true
		if OS.get_cmdline_user_args().has("sideline") or side.current:
			side.current = true
			var point: Vector3 = court._user.position
			side.position = point + Vector3(4.45,1.49,-1.78)
			side.look_at(point + Vector3(0,1.28,-.36))
		if release>0 and frame>release+124:
			break
	var result: Dictionary = court.result_dict()
	print("live result ",result)
	get_tree().quit(0 if result.fga==1 else 1)
