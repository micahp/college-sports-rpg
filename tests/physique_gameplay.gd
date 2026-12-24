extends Node
## Deterministic inputs to the real outdoor duel, using Eleven on both ends.
## -- muscular selects the second physique. No direct pose or ball changes.
var court: Node3D
var player: Node3D
var max_speed := 0.0
var gaits := {}
var peak_curve := 0.0
const BodyMetrics = preload("res://tests/body_metrics.gd")
var metrics := BodyMetrics.new()
var arms := {}
var prior := {}
var arm_frames := 0
var arm_faults := 0
var peak_step := 0.0
var peak_roll := 0.0
var contacts := 0
var worst_gap := 0.0
var min_facing := 1.0
var frames_measured := 0

class SpineTap extends SkeletonModifier3D:
	var owner_probe: Node
	func _process_modification_with_delta(_delta: float) -> void:
		owner_probe.sample(get_skeleton())

func _ready() -> void:
	GameState.reset()
	GameState.physique = "Muscular" if "muscular" in OS.get_cmdline_user_args() else "Athletic"
	court = preload("res://scenes/yard/duel.tscn").instantiate()
	add_child(court)
	court._rng.seed = 335
	player = court.eleven
	var tap := SpineTap.new()
	tap.owner_probe = self
	player._skeleton.add_child(tap)
	var last := -1
	var tick := 0
	var trip := 0
	var defended := false
	var crossed := false
	var retreat := false
	var recovery := false
	var bad_steps := 0
	process_priority = 1000
	if "clean" in OS.get_cmdline_user_args():
		for layer in court.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	for frame in 970:
		await get_tree().physics_frame
		# Consume only the final modifier pass. A shot can evaluate twice in a tick.
		# A new Yard possession teleports both players to their starting positions.
		if last != court.Phase.LIVE and court._phase == court.Phase.LIVE:
			prior.clear()
		for side in arms:
			var arm: Dictionary = arms[side]
			var fault := BodyMetrics.arm_faults(arm)
			if not fault.is_empty():
				arm_faults += 1
				if arm_faults <= 5: print("arm ", frame, side, " ", fault)
			if prior.has(side):
				peak_step = maxf(peak_step, absf(arm.flex - prior[side].flex))
				if court._phase == court.Phase.LIVE:
					peak_roll = maxf(peak_roll, absf(arm.sh_twist - prior[side].sh_twist))
			prior[side] = arm
			arm_frames += 1
		arms.clear()
		if last != court._phase:
			last = court._phase
			print(frame," phase ",last," defending ",court.defending," score ",court._team_score," ",court._opp_score)
			tick = 0
			if last == court.Phase.LIVE:
				trip += 1
			if last == court.Phase.FINAL:
				break
		if trip >= 3 and last == court.Phase.DEAD and tick > 36:
			break
		tick += 1
		var keys := []
		if last == court.Phase.LIVE:
			if court.defending:
				defended = true
				# Move laterally, recover at a sprint, then track the drive.
				if tick < 36:
					keys = ["move_right"]
				elif tick < 72:
					keys = ["move_left","sprint"]
				else:
					var diff: Vector3 = court.king.position - player.position
					if diff.x > 0.35: keys.append("move_right")
					if diff.x < -0.35: keys.append("move_left")
					if diff.z < 0.77: keys.append("move_up")
					if diff.z > 1.25: keys.append("move_down")
					if tick == 98: keys.append("shoot")
			else:
				if tick < 38: keys.append("move_right" if trip == 1 else "move_left")
				var shoot_at := 68 if trip == 3 else 102
				if tick >= 28 and tick < shoot_at: keys.append_array(["move_up","sprint"])
				if tick >= shoot_at and (not court._charging or court._meter_pos < 0.724): keys.append("shoot")
		for k in ["move_up","move_down","move_right","move_left","sprint","shoot"]:
			if k in keys: Input.action_press(k)
			elif Input.is_action_pressed(k): Input.action_release(k)
		if last == court.Phase.LIVE:
			# Seed 335 drives a right-to-left crossover and a defensive reversal.
			# Inspect the ball actually drawn, in the handler's local frame.
			if trip == 1 and player.ball_hit_floor and player._drib_side == "L":
				var lateral: float = (court._ball.position - player.position).dot(player.right())
				print("cross floor ", frame, " lateral m ", lateral)
				crossed = absf(lateral) < 0.16
			if court.defending and not player.pressure_stance:
				var forward: float = player.vel.dot(player.facing())
				if forward < -1.0 and absf(player.vel.dot(player.right())) < absf(forward) * 0.65:
					retreat = true
					if player._gait != "Backpedal": bad_steps += 1
				if forward > 4.0:
					recovery = true
					if player._gait != "Jog": bad_steps += 1
			max_speed = maxf(max_speed, player.vel.length())
			gaits[player._gait] = int(gaits.get(player._gait,0)) + 1
	print(GameState.physique," gaits ",gaits," speed ",max_speed," peak adjacent pitch change ",peak_curve," degrees, ",frames_measured," samples")
	print("cross ", crossed, " retreat ", retreat, " recovery ", recovery, " wrong steps ", bad_steps)
	print("dribble contacts ", contacts, " max surface error m ", worst_gap, " minimum facing ", min_facing)
	var contact_ok := contacts >= 50 and worst_gap <= 0.02 and min_facing >= 0.9
	print("arm samples ", arm_frames, " faults ", arm_faults, " max elbow step ", peak_step, " live shoulder roll step ", peak_roll)
	# Replay thresholds at 60 Hz, independent of the anatomical bounds.
	var arms_ok := arm_frames >= 1500 and arm_faults == 0 and peak_step < 25.0 and peak_roll < 35.0
	get_tree().quit(0 if arms_ok and contact_ok and crossed and retreat and recovery and bad_steps == 0 and trip >= 3 and defended and max_speed >= 4.0 and frames_measured > 250 and peak_curve <= 22.0 and gaits.has("Jog") and (gaits.has("SlideL") or gaits.has("SlideR") or gaits.has("Backpedal")) else 1)

## Camera only. Keep the ball, both athletes and enough court in view; lower
## and more lateral than the gameplay camera so the spine is visible.
func _process(_delta: float) -> void:
	if not is_instance_valid(court) or not is_instance_valid(player):
		return
	var p: Vector3 = player.flat()
	var other: Vector3 = court.king.flat()
	var center := p.lerp(other,0.28)
	var focus := center + Vector3.UP * 1.0
	var camera: Camera3D = court._camera
	var goal := center + Vector3(4.7,2.0,3.4)
	camera.position = goal
	camera.look_at(focus)
	camera.fov = 48.0

func sample(sk: Skeleton3D) -> void:
	for side in ["L", "R"]:
		arms[side] = metrics.arm(sk, side)
	if not is_instance_valid(player) or court._phase != court.Phase.LIVE or player.busy():
		return
	var pts: Array[Vector3] = []
	for b in ["Spine","Chest","UpperChest","Neck"]:
		pts.append(sk.get_bone_global_pose(sk.find_bone(b)).origin)
	var p0 := rad_to_deg(atan2(pts[1].z-pts[0].z,pts[1].y-pts[0].y))
	var p1 := rad_to_deg(atan2(pts[2].z-pts[1].z,pts[2].y-pts[1].y))
	var p2 := rad_to_deg(atan2(pts[3].z-pts[2].z,pts[3].y-pts[2].y))
	peak_curve = maxf(peak_curve,maxf(absf(p1-p0),absf(p2-p1)))
	frames_measured += 1

	# Compare the final palm and ball on the same tick, excluding gathers and flight.
	if not player.has_ball or court._holder != player or court._charging or court._layup:
		return
	if player._dphase_prev >= player._dribble_curve().contact:
		return
	var side: String = player._drib_side
	var palm: Vector3 = player.hand_position(side) + player.palm_offset(side)
	var to_ball: Vector3 = court._ball.global_position - palm
	contacts += 1
	worst_gap = maxf(worst_gap, absf(to_ball.length() - CourtDribble.RADIUS))
	min_facing = minf(min_facing, to_ball.normalized().dot(player.palm_normal(side)))
