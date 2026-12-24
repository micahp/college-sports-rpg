extends Node
## Alternate spectator camera. Let the AI close the gap, then try to drive.
func _ready() -> void:
	GameState.reset()
	GameState.look_id = "look_a"
	var court := preload("res://scenes/court/court_game.tscn").instantiate()
	add_child(court)
	var args := OS.get_cmdline_user_args()
	court._rng.seed = 41 if args.is_empty() else int(args[0])
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 40
	var tick := 0
	var focus := Vector3.ZERO
	var ball := ""
	var previous := {}
	var travel := 0.0
	var contacts := 0
	var horizontal := 0.0
	var arrival := {"L": -1, "R": -1}
	var gather := 0
	for frame in 605:
		await get_tree().physics_frame
		if court._phase == court.Phase.LIVE:
			tick += 1
			match tick:
				1: Input.action_press("move_up")
				46: Input.action_release("move_up")
				189: Input.action_press("move_left")
				226: Input.action_press("move_up")
				249: Input.action_release("move_left")
				297:
					Input.action_release("move_up")
					Input.action_press("shoot")
			if court._charging and court._meter_pos >= 0.72:
				Input.action_release("shoot")
		# Measure the final palms from last frame, before actor movement.
		var user = court._user
		if court._ball_mode == "held" and court._holder == user and court._phase == court.Phase.LIVE:
			var curve: Dictionary = user._dribble_curve()
			var phase: float = user._dribble_phase(curve)
			if phase > 0.06 and phase < curve.contact - 0.04:
				var palm: Vector3 = user.hand_position(user._drib_side) + user.palm_offset(user._drib_side)
				var offset: Vector3 = palm - court._ball.position
				horizontal += Vector2(offset.x,offset.z).length()
				contacts += 1
		if court._ball_mode == "secured" and court._holder != null:
			gather += 1
		if court._ball_mode in ["loose", "secured"]:
			var defender = court._defense[0]
			for side in ["L","R"]:
				var palm: Vector3 = defender.hand_position(side) + defender.palm_offset(side)
				if gather > 0 and previous.has(side):
					travel = maxf(travel,palm.distance_to(previous[side]))
					if arrival[side] < 0 and palm.distance_to(court._ball.position) < 0.15:
						arrival[side] = frame
				previous[side] = palm
		if court._ball_mode != ball:
			ball = court._ball_mode
			print(frame," ball ",ball)
		if not court._reach.is_empty() and court._reach.t == 0.0:
			print(frame," swipe ",court._reach.side)
		var target: Vector3 = court._user.position + Vector3(0,1.09,-0.6)
		focus = target if frame == 0 else focus.lerp(target, 0.17)
		camera.position = focus + Vector3(4.1,0.65,0.79)
		camera.look_at(focus)
		if court._phase == court.Phase.OPP:
			break
	if args.is_empty():
		var error := horizontal / maxi(1,contacts)
		print("Contact samples ",contacts," mean horizontal error ",error," m, peak palm step ",travel," m, arrivals ",arrival)
		var ok: bool = contacts >= 10 and error < 0.045 and gather > 20 and travel < 0.12
		ok = ok and arrival.L >= 0 and arrival.R >= 0 and abs(arrival.L - arrival.R) >= 3
		get_tree().quit(0 if ok else 1)
	else:
		get_tree().quit()
