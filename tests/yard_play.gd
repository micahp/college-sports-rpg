extends Node
## Godot Movie Maker fixture. Only the input actions and RNG seed are scripted.
func _ready() -> void:
	GameState.reset()
	GameState.look_id = "look_a"
	var baseline := OS.get_cmdline_user_args().has("baseline")
	var court := (load("res://scenes/court/court_game.tscn" if baseline else "res://scenes/yard/yard.tscn") as PackedScene).instantiate()
	add_child(court)
	court._rng.seed = 117
	var live := 0
	var last := -1
	for frame in 900:
		await get_tree().physics_frame
		if last != court._phase:
			print("frame ",frame, " phase ",court._phase, " score ",court._team_score, " live ", live)
			last = court._phase
		if court._phase == court.Phase.LIVE:
			live += 1
			match live:
				1: Input.action_press("move_right")
				5: Input.action_press("pick")
				7: Input.action_release("pick")
				27: Input.action_press("move_up")
				47: Input.action_release("move_right")
				71:
					Input.action_release("move_up")
					Input.action_press("shoot")
				180: Input.action_press("move_left")
				199: Input.action_release("move_left")
				208: Input.action_press("shoot")
			if court._charging and court._meter_pos >= 0.727:
				print("release ",frame," ",court._user.position," ",court._meter_pos)
				Input.action_release("shoot")
		if frame == 395 and not OS.get_cmdline_user_args().has("long"):
			break
		if frame in [1, 66, 153, 241, 270, 312, 369] and OS.get_cmdline_user_args().has("stills"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/s%d.png"%frame)
	print("result ",court.result_dict())
	get_tree().quit(0 if int(court.result_dict().fga)>0 else 1)
