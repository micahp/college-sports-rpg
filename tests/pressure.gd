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
	get_tree().quit()
