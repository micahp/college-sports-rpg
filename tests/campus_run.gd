extends Node
## Input replay for the opening day. Only use a fresh data directory, choices autosave.
var world
var frame := 0

func _ready() -> void:
	if SaveSystem.has_save() or not OS.get_cmdline_user_args().has("isolated"):
		push_error("Use a disposable data directory and pass -- isolated")
		get_tree().quit(1)
		return
	GameState.reset()
	GameState.look_id = "look_a"
	GameState.identity_id = "natural"
	GameState.player_name = "Eleven"
	GameState.begin_day()
	Game.arrival = "start"
	world = preload("res://scenes/world3d/campus3d.tscn").instantiate()
	add_child(world)
	await _wait(20)
	await _visit("jordan",false,1)
	await _visit("leader",true,0)
	print("day ",TimeSystem.day," period ",TimeSystem.period," done ",frame)
	get_tree().quit(0 if TimeSystem.period == 1 else 1)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		frame += 1
		if OS.get_cmdline_user_args().has("stills") and frame%60==20:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/quad%d.png"%frame)

func _visit(id: String, fast: bool, choice: int) -> void:
	var npc: Node3D = world.npcs[id]
	var p: Node3D = world.player
	if fast:
		Input.action_press("sprint")
	for i in 360:
		var v := npc.position-p.position
		v.y = 0.
		if v.length() < (2.05 if fast else 1.52):
			break
		v = v.normalized()
		Input.action_press("move_right" if v.x>0 else "move_left",absf(v.x))
		Input.action_press("move_down" if v.z>0 else "move_up",absf(v.z))
		await _wait(1)
	for a in ["sprint","move_up","move_down","move_right","move_left"]:
		Input.action_release(a)
	await _wait(18)
	print(frame," at ",p.position," meeting ",id," target ",world.current_target().get("label"))
	Input.action_press("interact")
	await _wait(3)
	Input.action_release("interact")
	var card = world.ui.card
	if not card.is_open() or world.current_target().get("node") != npc:
		push_error("Missed "+id)
		get_tree().quit(1)
		return
	for i in 6:
		await _wait(96)
		if card.choice_buttons().size():
			break
		card.advance()
	print(frame," choices ",card.choice_buttons().size())
	card.pick(choice)
	await _wait(112)
	card.advance()
	await _wait(56)
