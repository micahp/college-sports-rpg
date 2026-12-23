extends Node
## Exercise the real activity selector, court, result, reward and clock.
## Only run with a disposable data directory. The game autosaves.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("isolated") or SaveSystem.has_save():
		push_error("Use a disposable XDG_DATA_HOME and pass -- isolated")
		get_tree().quit(1)
		return
	GameState.reset()
	GameState.look_id = "look_a"
	TimeSystem.reset()
	TimeSystem.advance(1)
	var gym := preload("res://scenes/interiors/gym.tscn").instantiate()
	add_child(gym)
	await get_tree().process_frame
	for item: Dictionary in gym._interactables:
		if item.kind == "spot" and item.spot.id == "gym_court":
			gym._current = item
	gym._interact()
	var card = gym.ui.card
	var before := GameState.get_stat("energy")
	var interest := GameState.get_stat("coach_interest")
	var buttons: Array = card.choice_buttons()
	for i in buttons.size():
		print(buttons[i].text)
		if "The Yard" in buttons[i].text:
			card.pick(i)
	var court := get_tree().root.find_child("TheYard", true, false)
	if not court or gym.visible:
		push_error("Failed to launch The Yard")
		get_tree().quit(1)
		return
	court._rng.seed = 117
	await get_tree().process_frame
	print("Court viewport ", court.get_viewport().size)
	if court.get_viewport().size != Vector2i(get_viewport().get_visible_rect().size):
		push_error("The court does not fit the window")
		get_tree().quit(1)
		return
	for frame in 6000:
		await get_tree().physics_frame
		if court._phase == court.Phase.FINAL:
			break
		if court._phase == court.Phase.LIVE and court._holder == court._user:
			if not court._charging:
				Input.action_press("shoot")
			elif court._meter_pos >= .72:
				Input.action_release("shoot")
	Input.action_release("shoot")
	var result: Dictionary = court.result_dict()
	print(result)
	var done := court.find_child("FinalContinue", true, false)
	if not done or result.fga < 1:
		push_error("Game did not finish with a shot")
		get_tree().quit(1)
		return
	done.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var ok: bool = gym.visible and card.visible and not gym.busy and gym._camera.is_current()
	ok = ok and GameState.get_stat("energy") == before - 20
	ok = ok and GameState.get_stat("coach_interest") == interest + (3 if result.margin > 0 else 1)
	card.advance()
	await get_tree().create_timer(2.0).timeout
	ok = ok and TimeSystem.period == TimeSystem.Period.EVENING and SaveSystem.has_save()
	print("Yard return, rewards and clock ", ok)
	get_tree().quit(0 if ok else 1)
