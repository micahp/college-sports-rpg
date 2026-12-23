extends "res://scripts/court/court_game.gd"
const Venue = preload("res://scripts/yard/venue.gd")
const Kit = preload("res://scripts/yard/kit.gd")

func _ready() -> void:
	scenario = {"quarter":4, "clock":48.0, "team_score":18, "opp_score":20,
		"note":"King: “Football practice is over, Eleven. Show me that jumper.”",
		"team":{"short":"GOLD","off":55,"def":55},
		"opponent":{"short":"NAVY","name":"King’s crew","off":56,"def":55,
			"speed":1.0,"aggr":1.0,"color":"#122746","pnr":"drop"}}
	super()
	if not UIKit.is_touch() or OS.get_cmdline_user_args().has("keyboard"):
		for button: Control in [_pass_button,_pick_button,_shoot_button,_joystick]:
			button.hide()
		var keys := UIKit.label("WASD   Move      Shift   Sprint      Space   Shoot      C   Pick      F   Pass", 17)
		_layer.add_child(keys)
		keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		keys.position.y -= 26
		keys.add_theme_color_override("font_outline_color",Color("10182b"))
		keys.add_theme_constant_override("outline_size",5)
	_meter.anchor_left = .79
	_meter.anchor_right = .79
	_meter.offset_left = 0
	_meter.offset_right = 29
	_banner.anchor_top = .13
	_sub_banner.anchor_top = .13
	_banner.anchor_bottom = .13
	_sub_banner.anchor_bottom = .13
	_sub_banner.add_theme_font_size_override("font_size",18)
	_banner.add_theme_font_size_override("font_size",31)
	_show_banner("THE YARD",str(scenario.note),2.2)
	var leather := ShaderMaterial.new()
	leather.shader = preload("res://scripts/yard/leather.gdshader")
	_ball.material_override = leather
	_camera.fov = 51.0


func _update_ball(delta: float) -> void:
	super(delta)
	if _ball_mode == "shot":
		_ball.rotate_x(9.0 * delta)
	elif _ball_mode == "held":
		_ball.rotate_z(1.65 * delta)


func _build_arena() -> void:
	Venue.new().build(self)


func _build_actors() -> void:
	super()
	if CourtPlayerModel.students and not use_sprites:
		for i in _all.size():
			Kit.fit(_all[i],i)


func _place_camera() -> void:
	var p: Vector3 = _user.flat()
	var aim := p.lerp(HOOP_FLAT,.43)
	var eye := p + Vector3(p.x*.12+.52,3.33,5.67)
	if _phase == Phase.INTRO:
		var f := smoothstep(0.,2.4,_time)
		eye = p + Vector3(2.75,1.43,-2.64).rotated(Vector3.UP,-2.24*f)
		eye = eye.lerp(p+Vector3(.52,3.33,5.67),f*f)
		aim = (p+Vector3.UP*1.0).lerp(aim+Vector3.UP*1.45,f)
	else:
		aim.y = 1.47
		var wide := clampf((absf(p.x)-2.)/4.,0.,1.)
		eye.y += wide*1.5
		eye.z += wide*1.65
		if _phase == Phase.REBOUND or _holder != _user:
			aim = aim.lerp(_ball.position, .38)
			eye.z += 2.1
			eye.y += 1.6
		eye = _camera.position.lerp(eye,.13)
	_camera.position = eye
	_camera.look_at(aim, Vector3.UP)


func _show_final(result: Dictionary) -> void:
	super(result)
	if get_tree().current_scene == self:
		var exit := UIKit.button("Back to title", false, 48)
		_final_panel.find_child("FinalContinue", true, false).get_parent().add_child(exit)
		exit.pressed.connect(func() -> void:
			get_tree().change_scene_to_file("res://scenes/app/title.tscn"))
