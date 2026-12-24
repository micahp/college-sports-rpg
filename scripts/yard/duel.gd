extends "res://scripts/court/court_game.gd"
## First to eleven, alternating checks. The base game models one attacking
## unit, so swap its two roles each check while the human stays on Eleven.
const TARGET := 11
var eleven: Actor
var king: Actor
var defending := false
var other_stats: Dictionary
var drive_side := 1.0
var clock_in_trip := 0.0
var release_at := 0.72

func _ready() -> void:
	use_sprites = false
	scenario = {"clock": 240.0, "team_score": 0, "opp_score": 0,
		"team":{"short":"YOU"}, "opponent":{"short":"KING","aggr":1.15,"speed":1.0}}
	_shot_clock = 12.0
	other_stats = _stats.duplicate()
	super()
	_pass_button.hide()
	_pick_button.hide()
	_show_banner("THE YARD   /   FIRST TO 11", "King   “Football practice over? Good. Check up.”", 2.4)


func _build_arena() -> void:
	preload("res://scripts/yard/venue.gd").new().build(self)


func _build_actors() -> void:
	var players := Node3D.new()
	add_child(players)
	eleven = _make_actor(players, "male_shirt", {"Shirt":Color("ffb31e")}, 0)
	preload("res://scripts/world3d/varsity.gd").new().dress_for_game(eleven._skeleton, GameState.physique)
	king = _make_actor(players,"male_casual",{"Shirt":Color("152644"),"Pants":Color("f2e8d7"),
		"Skin":CharacterAppearance.SKIN_TONES.brown, "Hair":Color("23191a")}, 1)
	king.set_height(1.045)
	_all = [eleven,king]
	_assign_roles()


func _assign_roles() -> void:
	_user = king if defending else eleven
	var guard := eleven if defending else king
	_offense = [_user]
	_defense = [guard]
	_user.team = 0
	_user.is_user = true
	_user.man = null
	guard.man = _user
	guard.team = 1
	guard.is_user = false


func _reset_positions(_kind: String) -> void:
	_user.position = Vector3(0,0,-4.4)
	var guard: Actor = _defense[0]
	guard.position = Vector3(0,0,-6.3)
	guard.track = _user.flat()
	for a: Actor in _all:
		a.stop()
		a.stagger = 0.0
		a.beaten = 0.0
		a.reach_cd = 0.55
		a.face_point(HOOP_FLAT if a == _user else _user.flat())


func _start_possession() -> void:
	_contest.clear()
	_reach.clear()
	_layup = false
	_shooter = null
	_pick_used = true
	_possession_kind = "half"
	_clock = 240.0
	_shot_clock = 12.0
	clock_in_trip = 0.0
	drive_side = -1.0 if _rng.randf() < 0.5 else 1.0
	release_at = METER_CENTER + _rng.randf_range(-0.125,0.125)
	_reset_positions("half")
	_give_ball(_user)
	_catch_grace = 0.5
	_shoot_held = Input.is_action_pressed("shoot")
	_shoot_button.text = "STEAL" if defending else "SHOOT"
	_set_phase(Phase.LIVE,0.0)
	_show_toast("Guard King. Tap STEAL or press Space to reach." if defending else "Your ball. Hold and release to shoot.")


func _simulate_opponent() -> void:
	if maxi(_team_score,_opp_score) >= TARGET:
		if defending:
			_swap()
		_finish()
		return
	_swap()
	_start_possession()


func _swap() -> void:
	defending = not defending
	var points := _team_score
	_team_score = _opp_score
	_opp_score = points
	var line := _stats
	_stats = other_stats
	other_stats = line
	_assign_roles()


func _begin_rebound() -> void:
	_end_possession("Miss", "Check up")


func _call_pick() -> void:
	pass


func _read_input() -> void:
	if not defending:
		super()
		return
	var held := Input.is_action_pressed("shoot") or _shoot_button.button_pressed
	if held and not _shoot_held and _phase == Phase.LIVE and not _charging and not _layup and _holder == king:
		if eleven.reach_cd <= 0 and _reach.is_empty() and eleven.flat().distance_to(king.flat()) < 1.45:
			_start_reach(eleven)
	_shoot_held = held


func _tick_reach(delta: float) -> void:
	if not defending or not _reach.is_empty():
		super(delta)


func _check_blowby(delta: float) -> void:
	if not defending:
		super(delta)


func _move_defense(delta: float) -> void:
	if not defending:
		super(delta)
		return
	var stick := _input_vector()
	eleven.move_with(Vector3(stick.x,0,stick.y) * (SPRINT_SPEED if _sprinting() else USER_SPEED),delta,22.0)


func _move_user(delta: float) -> void:
	if not defending:
		super(delta)
		return
	if _layup:
		return
	clock_in_trip += delta
	if _charging:
		king.move_with(Vector3.ZERO,delta,30.0)
		king.face_point(HOOP_FLAT)
		return
	if _holder != king:
		king.step_toward(_ball.position,4.0,delta)
		return
	var target := Vector3(2.35 * drive_side,0,-6.2)
	if clock_in_trip > 0.82:
		target = HOOP_FLAT + Vector3(0.55 * drive_side,0,0.75)
	king.step_toward(target,3.65,delta,18.0)
	if clock_in_trip > 2.85 or _in_layup_range() or (clock_in_trip > 1.25 and king.flat().distance_to(eleven.flat()) > 2.3):
		if _in_layup_range():
			_begin_layup()
		else:
			_begin_shot()
			_meter.hide()


func _tick_live(delta: float) -> void:
	super(delta)
	if defending and _charging and _meter_pos >= release_at:
		_release_shot()


func _refresh_scoreboard() -> void:
	super()
	_home_label.text = "YOU  %d" % (_opp_score if defending else _team_score)
	_away_label.text = "%d  KING" % (_team_score if defending else _opp_score)
	_clock_label.text = "TO 11"


func _update_markers() -> void:
	super()
	_user_ring.position = eleven.flat()+Vector3.UP*0.03


func _place_camera() -> void:
	var center := eleven.flat().lerp(king.flat(), 0.48)
	var target := center.lerp(HOOP_FLAT,0.30) + Vector3.UP*1.45
	if _phase == Phase.SHOT:
		target = target.lerp(_ball.position,0.34)
	var eye := center+Vector3(2.45,3.38,5.8)
	if _phase == Phase.INTRO:
		var t := smoothstep(0.0,2.35,_time)
		eye = center + Vector3(4.2,1.45,0.4).lerp(eye-center,t)
		target = (center+Vector3.UP*1.05).lerp(target,t)
	_camera.position = eye if _time < 0.05 else _camera.position.lerp(eye,0.12)
	_camera.look_at(target)


func _show_final(result: Dictionary) -> void:
	super(result)
	var col := _final_panel.find_child("FinalContinue",true,false).get_parent()
	col.get_child(1).text = "YOU  %d   –   %d  KING" % [_team_score,_opp_score]
	col.get_child(3).text = "The Yard   ·   First to 11"
	col.get_child(0).text = "You beat King" if _team_score > _opp_score else "King wins"
	var back := UIKit.button("Back to title",false,40)
	col.add_child(back)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/app/title.tscn"))


func _show_banner(text: String, sub: String, seconds: float) -> void:
	if defending and _phase == Phase.SHOT and _shot_made:
		text = "King   +%d" % _shot_points
	super(text,sub,seconds)
