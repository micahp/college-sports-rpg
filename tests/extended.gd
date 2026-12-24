extends Node
## Continuous game capture. Only controller actions and an optional spectator lens.
const KEYS := ["move_left", "move_right", "move_up", "move_down", "sprint", "pick", "pass", "shoot"]

func _ready() -> void:
	GameState.reset()
	var args := OS.get_cmdline_user_args()
	var comparison := args.has("comparison")
	var close_comparison := comparison and args.has("close")
	if "muscular" in OS.get_cmdline_user_args():
		GameState.physique = "Muscular"
	GameState.look_id = "look_a"
	var court := preload("res://scenes/court/court_game.tscn").instantiate()
	if comparison or args.has("replay") or args.has("inputs"):
		court.scenario = court.demo_scenario()
		court.scenario["seed"] = 117
	add_child(court)
	if close_comparison:
		court._layer.hide() # capture-only: keep the athletes unobscured, inputs remain active
	if not (comparison or args.has("replay") or args.has("inputs")):
		court._rng.seed = 117
	var lens := Camera3D.new()
	add_child(lens)
	lens.fov = 43.0
	var trip := -1
	var short_run := OS.get_cmdline_user_args().has("two-trips")
	var inputs := PackedStringArray()
	var gaits := {}
	var max_speed := 0.0
	var live_frames := 0
	var input_path := ""
	if args.has("inputs"):
		input_path = args[args.find("inputs") + 1]
	var replay := PackedStringArray()
	if args.has("replay"):
		var replay_path := args[args.find("replay") + 1]
		if not FileAccess.file_exists(replay_path):
			push_error("Replay not found: " + replay_path)
			get_tree().quit(1)
			return
		replay = FileAccess.get_file_as_string(replay_path).strip_edges().split("\n")
	assert(court._all.size() == 10)
	var tick := 0
	var last := -1
	var shot := false
	var focus := Vector3.ZERO
	var swiping := false
	for frame in 5100:
		await get_tree().physics_frame
		if court._phase != last:
			print(frame," phase ",court._phase," ",court._user.position," ",court.result_dict())
			if court._phase == court.Phase.LIVE:
				trip += 1
				tick = 0
				shot = false
			last = court._phase
		var keys := []
		if not court._reach.is_empty() and not swiping:
			print(frame, " swipe ", court._reach.side)
		swiping = not court._reach.is_empty()
		if last == court.Phase.LIVE:
			tick += 1
			var play := trip % 6
			match play:
				0:
					if tick < 47: keys.append("move_right")
					if tick == 5: keys.append("pick")
					if tick >= 27 and tick < 71: keys.append("move_up")
				1:
					if tick < 53: keys.append("move_left")
					elif tick < 116: keys.append("move_right")
					if tick >= 80 and tick < 193:
						keys.append_array(["move_up", "sprint"])
				2:
					if tick == 9: keys.append("pick")
					if tick > 37 and tick < 86: keys.append("move_left")
					if tick == 99: keys.append("pass")
					if tick >= 100 and tick < 167: keys.append("move_up")
				3:
					if tick > 113 and tick < 156: keys.append("move_right")
					if tick >= 156 and tick < 197: keys.append("move_left")
					if tick >= 155 and tick < 244: keys.append("move_up")
				4:
					if tick == 24: keys.append("pick")
					if tick < 62: keys.append("move_left")
					if tick > 62 and tick < 117: keys.append("move_right")
					if tick >= 86 and tick < 185: keys.append_array(["sprint", "move_up"])
				5:
					if tick < 70: keys.append("move_right")
					if tick == 74: keys.append("pass")
					if tick >= 75 and tick < 148: keys.append_array(["move_up", "move_left"])
			if tick >= [71,193,187,244,185,163][play] and not shot and court._holder == court._user:
				if court._charging and court._meter_pos >= [0.727,0.61,0.70,0.754,0.726,0.67][play]:
					shot = true
				else:
					keys.append("shoot")
		if not replay.is_empty():
			if frame >= replay.size():
				break
			keys = Array(replay[frame].split(",", false))
		var mask := PackedStringArray()
		for key in KEYS:
			if key in keys: mask.append(key)
		inputs.append(",".join(mask) if not mask.is_empty() else "-")
		if last == court.Phase.LIVE:
			live_frames += 1
			max_speed = maxf(max_speed, court._user.vel.length())
			gaits[court._user._gait] = int(gaits.get(court._user._gait, 0)) + 1
		for key in KEYS:
			if key in keys:
				Input.action_press(key)
			elif Input.is_action_pressed(key):
				Input.action_release(key)
		if OS.get_cmdline_user_args().has("sideline") or comparison:
			lens.current = true
			var target: Vector3 = court._user.position.lerp(court._ball.position, 0.85 if last == court.Phase.SHOT else 0.35)
			target.y = maxf(1.35, court._ball.position.y * 0.84) if last == court.Phase.SHOT else 1.35
			if close_comparison:
				target = court._user.position + Vector3.UP * 1.05
			focus = target if frame == 0 or focus.distance_to(target) > 6.0 else focus.lerp(target, 0.12)
			lens.position = focus + (Vector3(5.9, 1.9, 3.0) if close_comparison else (Vector3(9.2, 4.6, 6.0) if comparison else Vector3(6.3, 1.85, 2.8)))
			lens.look_at(focus + (Vector3.ZERO if close_comparison else Vector3(0,0,-0.7)))
		if last == court.Phase.FINAL or (trip >= (2 if comparison else (1 if short_run else 7)) and last == court.Phase.OPP and replay.is_empty()):
			break
	if input_path != "":
		var stream := FileAccess.open(input_path, FileAccess.WRITE)
		stream.store_string("\n".join(inputs) + "\n")
	print("comparison frames ", inputs.size(), " live ", live_frames, " gaits ", gaits, " max speed ", max_speed, " actors ", court._all.size(), " input SHA ", "\n".join(inputs).sha256_text())
	print("extended result ",court.result_dict())
	get_tree().quit(0 if trip >= (2 if comparison else (1 if short_run else 4)) and (replay.is_empty() or inputs.size() == replay.size()) else 1)
