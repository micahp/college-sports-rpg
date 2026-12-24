class_name CourtPlayerModel
extends RefCounted
## Builds a court player: the standard-skeleton base character
## (assets/court/player.glb) with a cloth uniform mesh, hair, and one
## AnimationPlayer holding every court clip. Locomotion clips come from the
## animation library that shares the model's skeleton; basketball clips are
## CMU mocap retargeted by the engine at import (bone maps in assets/court).

const MODEL: String = "res://assets/court/player.glb"
const UAL: String = "res://assets/court/ual_standard.glb"
const HAIR_STYLES: Array[String] = ["Hair_Buzzed", "Hair_SimpleParted"]
## clip name in game -> [source file, animation name in that file, loops, is mocap]
const CLIPS: Dictionary = {
	"Idle": [UAL, "Idle", true, false],
	"Walk": [UAL, "Walk", true, false],
	"Jog": [UAL, "Jog_Fwd", true, false],
	"Sprint": [UAL, "Sprint", true, false],
	"Jump": [UAL, "Jump_Start", false, false],
	"Clap": [UAL, "Interact", false, false],
	"Reach": [UAL, "Interact", false, false],
	"Pass": [UAL, "Push", false, false],
	"SwipeCMU": ["res://assets/court/swipe_cmu_56_04.glb", "SwipeCMU", false, true],
	"DribbleRun": ["res://assets/court/dribble_run.glb", "dribble_run", true, true],
	"SlideL": ["res://assets/court/slide_l.glb", "slide_l", true, true],
	"SlideR": ["res://assets/court/slide_r.glb", "slide_r", true, true],
	"Backpedal": ["res://assets/court/backpedal.glb", "backpedal", true, true],
	"JogM": ["res://assets/court/jog.glb", "jog_b", true, true],
	"Run": ["res://assets/court/run.glb", "run", true, true],
	"JumpShot": ["res://assets/court/jumpshot.glb", "jumpshot", false, true],
	"Layup": ["res://assets/court/layup.glb", "layup", false, true],
}

const GROUND_OFFSETS: Dictionary = {"DribbleRun": -0.004, "JumpShot": -0.004, "Layup": -0.006, "SlideL": 0.048, "SlideR": 0.016, "JogM": 0.041, "Run": -0.040}

## Ground speed (m/s) each loop was recorded or authored at. Mocap values
## are the performer's measured travel; library values come from its
## root-motion file. Playback is scaled by actual speed / this, so a planted
## foot stays planted. Jog uses the effective ground speed on the student rig
## (5.08 m/s), rather than the 5.36 m/s source-root speed.
const CLIP_SPEED: Dictionary = {"Walk": 0.97, "JogM": 2.68, "Run": 3.60, "Jog": 5.08, "Sprint": 8.25,
	"DribbleRun": 1.43, "SlideR": 2.63, "SlideL": 2.24, "Backpedal": 1.22}

## When the left foot lands in each loop (seconds into the clip). Every loop
## holds one stride, so a gait switch can start the new clip at the same
## point in the stride as the old one. Measured by tests/court_model_view.
const CLIP_STRIKE: Dictionary = {"Walk": 0.100, "JogM": 0.223, "Run": 0.315, "Jog": 0.027, "DribbleRun": 0.325,
	"SlideL": 0.320, "SlideR": 0.029, "Backpedal": 0.741}
## Which way each loop travels in the body's frame (x = right, y = forward).
const CLIP_DIR: Dictionary = {"Walk": Vector2(0, 1), "JogM": Vector2(0, 1), "Run": Vector2(0, 1),
	"Jog": Vector2(0, 1), "DribbleRun": Vector2(0, 1), "SlideL": Vector2(-1, 0), "SlideR": Vector2(1, 0),
	"Backpedal": Vector2(0, -1)}

## The game's own campus students (assets/characters) as court players: the
## same model the rest of the game uses, retargeted to the court's clips.
const STUDENT: String = "res://assets/court/students/Male_Casual.fbx"
## Basketball mocap retargeted onto the student by MocapRetarget instead of the
## engine's import retarget (which folds the chest on these and drops the jump).
const Retarget = preload("res://scripts/court/mocap_retarget.gd")
const RETARGETED: Array[String] = ["JumpShot", "Layup", "DribbleRun", "SlideL", "SlideR", "Backpedal", "SwipeCMU"]
## Off: those clips keep the engine's import retarget (for side-by-side checks).
static var mocap_retarget: bool = true
static var students: bool = true
static var _library: AnimationLibrary
static var _skin_shader: Shader
static var _cloth_shader: Shader


## colors: Skin, Shirt, Pants, Socks (shoes), Hair. `hair` picks a style by
## index; -1 leaves the head shaved. `bulk` is muscle: 0 is a lean college
## build, 1 is the bodybuilder the mesh was sculpted as.
static func build(colors: Dictionary, hair: int = 0, bulk: float = 0.0) -> Node3D:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	model.name = "Model"
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.shader = _get_skin_shader()
	skin.set_shader_parameter("skin_tex", load("res://assets/court/player_T_Superhero_Male_Dark.png"))
	skin.set_shader_parameter("skin_tint", colors.get("Skin", Color(0.48, 0.34, 0.24)))
	skin.set_shader_parameter("shoes", colors.get("Socks", Color.WHITE))
	skin.set_shader_parameter("definition", 0.3 + 0.7 * clampf(bulk, 0.0, 1.0))
	var style: int = hair % HAIR_STYLES.size() if hair >= 0 else -1
	skin.set_shader_parameter("hair_mask", Vector2(1.0 if style == 0 else 0.0, 1.0 if style == 1 else 0.0))
	skin.set_shader_parameter("hair_color", colors.get("Hair", Color(0.08, 0.07, 0.06)))
	var cloth: ShaderMaterial = ShaderMaterial.new()
	cloth.shader = _get_cloth_shader()
	cloth.set_shader_parameter("jersey", colors.get("Shirt", Color.WHITE))
	cloth.set_shader_parameter("shorts", colors.get("Pants", Color.WHITE))
	var hair_mat: StandardMaterial3D = StandardMaterial3D.new()
	hair_mat.albedo_color = colors.get("Hair", Color(0.08, 0.07, 0.06))
	hair_mat.roughness = 0.9
	var wanted: String = HAIR_STYLES[hair % HAIR_STYLES.size()] if hair >= 0 else ""
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh_name: String = str(mi.name)
		var shape: int = mi.find_blend_shape_by_name("Bulk")
		if shape >= 0:
			mi.set_blend_shape_value(shape, clampf(bulk, 0.0, 1.0))
		if mesh_name == "SuperHero_Male":
			mi.material_override = skin
		elif mesh_name == "Uniform":
			mi.material_override = cloth
		elif mesh_name.begins_with("Hair_"):
			mi.visible = mesh_name == wanted
			mi.material_override = hair_mat
		elif mesh_name == "Eyebrows":
			mi.material_override = hair_mat
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	player.add_animation_library("", library())
	return model


static func build_student(colors: Dictionary) -> Node3D:
	var model: Node3D = (load(STUDENT) as PackedScene).instantiate()
	model.name = "Model"
	# The game scales the root for a player's height, so the rig's own size
	# (it imports ~4.8 m tall) is applied one level down.
	(model.get_node("HumanArmature") as Node3D).scale *= CharacterAppearance.CHARACTER_SCALE
	var wanted: Dictionary = {"Skin": colors.get("Skin", Color(0.48, 0.34, 0.24)),
		"Hair": colors.get("Hair", Color(0.08, 0.07, 0.06)), "Shirt": colors.get("Shirt", Color.WHITE),
		"Pants": colors.get("Pants", Color.WHITE), "Socks": colors.get("Socks", Color.WHITE)}
	var mi: MeshInstance3D = CharacterAppearance.find_mesh(model)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.mesh = _crotch_reweighted(mi.mesh, mi.skin)
	# The FBX Body controller and deforming pelvis are separate bones.
	# Keep waist vertices on the pelvis as the controller tilts.
	var skin := mi.skin.duplicate() as Skin
	var pelvis := -1
	var body := -1
	for bind in skin.get_bind_count():
		match str(skin.get_bind_name(bind)):
			"Spine": pelvis = bind
			"Hips": body = bind
	if pelvis >= 0 and body >= 0:
		skin.set_bind_name(body, skin.get_bind_name(pelvis))
		skin.set_bind_pose(body, skin.get_bind_pose(pelvis))
		mi.skin = skin
	for i in mi.mesh.get_surface_count():
		var base: Material = mi.mesh.surface_get_material(i)
		if base != null and wanted.has(base.resource_name):
			var mat: StandardMaterial3D = (base as StandardMaterial3D).duplicate()
			mat.albedo_color = wanted[base.resource_name]
			mi.set_surface_override_material(i, mat)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	for lib: StringName in player.get_animation_library_list():
		player.remove_animation_library(lib)
	player.add_animation_library("", library())
	return model


## The student's shorts have a seam of vertices along the crotch and back panel, at the lowest edge
## of the shorts, that the source weights almost wholly to the hips, while the vertices around them
## follow the thighs. The defensive slide throws the legs far apart, the seam stays on the pelvis, and
## the triangles between it and the thigh vertices stretch into spikes (a jagged skirt hanging behind
## the player). Here that seam follows the nearer thigh: SEAM_TO_THIGH of its hip weight moves to the
## upper leg whose joint is closer to the vertex, shared between both when it is central.
const SEAM_TO_THIGH: float = 0.65
const SEAM_BAND: float = 0.3  # lowest fraction of the shorts' height that counts as the seam
static var _reweighted: Dictionary = {}

static func _crotch_reweighted(mesh: ArrayMesh, skin: Skin) -> ArrayMesh:
	var key: int = mesh.get_instance_id()
	if _reweighted.has(key):
		return _reweighted[key]
	var names: Array = []
	for i in skin.get_bind_count():
		names.append(str(skin.get_bind_name(i)))
	var hips: int = names.find("Hips")
	var left: int = names.find("LeftUpperLeg")
	var right: int = names.find("RightUpperLeg")
	if hips < 0 or left < 0 or right < 0:
		return mesh
	var out: ArrayMesh = ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var mat: Material = mesh.surface_get_material(s)
		var fmt: int = mesh.surface_get_format(s)
		if mat != null and mat.resource_name == "Pants":
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / verts.size()
			# The FBX vertex buffer is Z-up before the armature transform.
			var min_height: float = INF
			var max_height: float = -INF
			for v: Vector3 in verts:
				min_height = minf(min_height, v.z)
				max_height = maxf(max_height, v.z)
			for v in verts.size():
				if verts[v].z > min_height + (max_height - min_height) * SEAM_BAND:
					continue
				var slot_hips: int = -1
				for k in per:
					if bones[v * per + k] == hips and wts[v * per + k] > 0.5:
						slot_hips = k
				if slot_hips < 0:
					continue
				var d_left: float = (skin.get_bind_pose(left) * verts[v]).length()
				var d_right: float = (skin.get_bind_pose(right) * verts[v]).length()
				var share_left: float = 0.5 if absf(d_left - d_right) < 0.1 * minf(d_left, d_right) else (1.0 if d_left < d_right else 0.0)
				var moved: float = wts[v * per + slot_hips] * SEAM_TO_THIGH
				wts[v * per + slot_hips] -= moved
				for pair: Array in [[left, share_left], [right, 1.0 - share_left]]:
					if float(pair[1]) <= 0.0:
						continue
					var slot: int = -1
					for k in per:
						if bones[v * per + k] == int(pair[0]):
							slot = k
					if slot < 0:
						for k in per:
							if wts[v * per + k] <= 0.0 and slot < 0:
								slot = k
						if slot < 0:
							continue
						bones[v * per + slot] = int(pair[0])
					wts[v * per + slot] += moved * float(pair[1])
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = wts
		var flags: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == 8 * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() else 0
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arr, [], {}, flags)
		out.surface_set_material(s, mat)
		out.surface_set_name(s, mesh.surface_get_name(s))
	_reweighted[key] = out
	return out


static func find_skeleton(model: Node) -> Skeleton3D:
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null


## One shared library: every clip, renamed and with its loop mode set.
static func library() -> AnimationLibrary:
	if _library != null:
		return _library
	_library = AnimationLibrary.new()
	var sources: Dictionary = {}
	for clip: String in CLIPS:
		var spec: Array = CLIPS[clip]
		var path: String = spec[0]
		if not sources.has(path):
			sources[path] = (load(path) as PackedScene).instantiate()
		var src: AnimationPlayer = (sources[path] as Node).find_children("*", "AnimationPlayer", true, false)[0]
		if not src.has_animation(spec[1]):
			push_warning("court clip missing: %s in %s" % [spec[1], path])
			continue
		var anim: Animation = src.get_animation(spec[1]).duplicate()
		anim.loop_mode = Animation.LOOP_LINEAR if spec[2] else Animation.LOOP_NONE
		_library.add_animation(clip, anim)
	if students and mocap_retarget:
		_retarget_mocap(sources)
	if students:
		_correct_folded_locomotion()
	if students and mocap_retarget and _library.has_animation("SwipeCMU"):
		var source: Animation = _library.get_animation("SwipeCMU")
		var adapted: Animation = _adapt_swipe_mocap(source)
		_library.remove_animation("SwipeCMU")
		_library.add_animation("SwipeCMU", adapted)
		_library.add_animation("SwipeCMU_R", _library.get_animation("SwipeCMU").duplicate())
		var left_swipe: Animation = _mirror_swipe(adapted)
		_reset_swipe_free_arm_to_idle(left_swipe, "Right")
		_library.add_animation("SwipeCMU_L", left_swipe)
	for scene: Node in sources.values():
		scene.free()
	_ground_clips()
	_calm_shoulders()
	# Keep the planted shuffle pose while the defender waits. A running clip
	# here cycles one wrist even while both feet are stationary.
	var shuffle := _library.get_animation("SlideR")
	var hold := Animation.new()
	for track in shuffle.get_track_count():
		if shuffle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var idx := hold.add_track(Animation.TYPE_ROTATION_3D)
			hold.track_set_path(idx, shuffle.track_get_path(track))
			hold.rotation_track_insert_key(idx, 0, shuffle.rotation_track_interpolate(track, 0.20))
	_library.add_animation("GuardHold", hold)
	_borrow_run_arms("Jog")
	_neutral_upper("Pass")
	_neutral_upper("Reach")
	_neutral_upper("Clap")
	return _library


## The imported library gait tracks bend the student thorax 39-60 degrees
## forward while its lower spine is almost upright. Rebuild the three spine
## rotation tracks on the actual destination rig, keeping the motion's overall
## inclination and twist. Correct only the excess curvature relative to the
## student's rest; no run-time joint owner is added.
const SPINE_CURVE_LIMIT := 14.0
static func _correct_folded_locomotion() -> void:
	var student: Node = (load(STUDENT) as PackedScene).instantiate()
	var sk := find_skeleton(student)
	var chain: Array[int] = []
	var rest_dirs: Array[Vector3] = []
	for name in ["Spine","Chest","UpperChest","Neck"]:
		chain.append(sk.find_bone(name))
	for i in 3:
		rest_dirs.append((sk.get_bone_global_rest(chain[i+1]).origin - sk.get_bone_global_rest(chain[i]).origin).normalized())
	var rest_axis := (sk.get_bone_global_rest(chain[3]).origin - sk.get_bone_global_rest(chain[0]).origin).normalized()
	for clip in ["Idle","Walk","JogM","Run","Jog","Sprint"]:
		if not _library.has_animation(clip):
			continue
		var a: Animation = _library.get_animation(clip)
		var tracks: Array[int] = []
		for i in 3:
			var matched := -1
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and str(a.track_get_path(t)).get_slice(":",1) == sk.get_bone_name(chain[i]):
					matched = t
					break
			tracks.append(matched)
		var by_bone := Retarget._tracks_by_bone(a)
		var times: Array[float] = []
		var frames: Array = []
		for frame in ceili(a.length * 60.0) + 1:
			var time := minf(a.length, frame / 60.0)
			times.append(time)
			var globals := Retarget._pose_globals(sk, a, by_bone, time)
			var axis: Vector3 = (globals[chain[3]].origin - globals[chain[0]].origin).normalized()
			var alignment := Quaternion(rest_axis, axis)
			var goals: Array[Vector3] = []
			for i in 3:
				var actual: Vector3 = (globals[chain[i+1]].origin - globals[chain[i]].origin).normalized()
				var neutral: Vector3 = alignment * rest_dirs[i]
				var deviation := rad_to_deg(actual.angle_to(neutral))
				goals.append(neutral.slerp(actual, minf(1.0, SPINE_CURVE_LIMIT / maxf(deviation, 0.001))).normalized())
			var rotations: Array[Quaternion] = []
			var parent: Transform3D = globals[sk.get_bone_parent(chain[0])]
			for i in 3:
				var bone: int = chain[i]
				var source_parent: Transform3D = globals[sk.get_bone_parent(bone)]
				var local: Transform3D = source_parent.affine_inverse() * globals[bone]
				var next_local: Transform3D = (globals[bone] as Transform3D).affine_inverse() * globals[chain[i+1]]
				var pose: Transform3D = parent * local
				var current: Vector3 = (pose.basis * next_local.origin).normalized()
				var basis := Basis(Quaternion(current, goals[i])) * pose.basis
				var q := (parent.basis.inverse() * basis).get_rotation_quaternion()
				rotations.append(q)
				parent = Transform3D(basis, pose.origin)
			frames.append(rotations)
		for i in 3:
			var t := tracks[i]
			if t < 0:
				t = a.add_track(Animation.TYPE_ROTATION_3D)
				a.track_set_path(t,NodePath("%GeneralSkeleton:" + sk.get_bone_name(chain[i])))
			for k in range(a.track_get_key_count(t)-1,-1,-1):
				a.track_remove_key(t,k)
			for k in times.size():
				a.rotation_track_insert_key(t,times[k],frames[k][i])
	student.free()


## Mocap from another body lands a little high or low after retargeting.
## GROUND_OFFSETS (metres, measured by tests/court_model_view) lifts each
## clip's hips track so the planted foot meets the floor like Idle's does.
## The QA test fails if any clip is more than 2 cm off, so re-measure there
## whenever a clip is rebuilt.
static func _ground_clips() -> void:
	for clip: String in GROUND_OFFSETS:
		if not _library.has_animation(clip):
			continue
		var delta: float = GROUND_OFFSETS[clip]
		var anim: Animation = _library.get_animation(clip)
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or not str(anim.track_get_path(t)).ends_with(":Hips"):
				continue
			for k in anim.track_get_key_count(t):
				var v: Vector3 = anim.track_get_key_value(t, k)
				anim.track_set_key_value(t, k, v + Vector3(0, delta, 0))


## Idle holds its feet staggered front to back, with the knees bent unevenly.
## For every key the clip's own spacing and height are kept, both ankles are
## moved to the same depth, and each leg is solved with two-bone IK (the knee
## bends by whatever that depth needs, and forward is the pole). Only the leg
## rotations change; the hips, spine, and arms keep the clip's motion.
static var _idle_balanced: bool = false


## Runs once, on the skeleton the clip will play on (its rest pose is the
## normalised character, not the source file's).
static func balance_idle_once(sk: Skeleton3D) -> void:
	if _idle_balanced or sk == null or _library == null or not _library.has_animation("Idle"):
		return
	_idle_balanced = true
	_balance_idle(sk)


static func _balance_idle(sk: Skeleton3D) -> void:
	if sk == null:
		return
	var anim: Animation = _library.get_animation("Idle")
	var leg_bones: Array[String] = ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
	var tracks: Dictionary = {}
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var bone: String = str(anim.track_get_path(t)).get_slice(":", 1)
		if bone in leg_bones:
			tracks[bone] = t
	if tracks.size() < leg_bones.size():
		push_warning("court idle: leg tracks missing, idle left unbalanced")
		return
	var times: Array[float] = []
	for bone: String in leg_bones:
		var t: int = tracks[bone]
		for k in anim.track_get_key_count(t):
			var time: float = anim.track_get_key_time(t, k)
			if not times.has(time):
				times.append(time)
	var solved: Dictionary = {}
	for time: float in times:
		_pose_track_at(anim, sk, time)
		solved[time] = _solve_legs(sk)
	for bone: String in leg_bones:
		var t: int = tracks[bone]
		for k in anim.track_get_key_count(t):
			var time: float = anim.track_get_key_time(t, k)
			anim.track_set_key_value(t, k, solved[time][bone])
	sk.reset_bone_poses()


static func _pose_track_at(anim: Animation, sk: Skeleton3D, time: float) -> void:
	sk.reset_bone_poses()
	for t in anim.get_track_count():
		var bi: int = sk.find_bone(str(anim.track_get_path(t)).get_slice(":", 1))
		if bi < 0:
			continue
		if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bi, anim.rotation_track_interpolate(t, time))
		elif anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(bi, anim.position_track_interpolate(t, time))
	sk.force_update_all_bone_transforms()


## Solves both legs at the current pose and returns each leg bone's pose rotation.
static func _solve_legs(sk: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	# Both ankles sit under the hips' depth: the body stays centred over the feet.
	var ankle_z: float = sk.get_bone_global_pose(sk.find_bone("Hips")).origin.z
	for side: String in ["Left", "Right"]:
		var bu: int = sk.find_bone(side + "UpperLeg")
		var bl: int = sk.find_bone(side + "LowerLeg")
		var bf: int = sk.find_bone(side + "Foot")
		var hip: Vector3 = sk.get_bone_global_pose(bu).origin
		var knee: Vector3 = sk.get_bone_global_pose(bl).origin
		var ankle: Vector3 = sk.get_bone_global_pose(bf).origin
		var gu: Basis = sk.get_bone_global_pose(bu).basis
		var gl: Basis = sk.get_bone_global_pose(bl).basis
		var gf: Basis = sk.get_bone_global_pose(bf).basis
		var l1: float = hip.distance_to(knee)
		var l2: float = knee.distance_to(ankle)
		var to_target: Vector3 = Vector3(ankle.x, ankle.y, ankle_z) - hip
		var d: float = clampf(to_target.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
		var u: Vector3 = to_target.normalized()
		var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
		var h: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
		var pole: Vector3 = Vector3(0, 0, 1) - u * u.z
		if pole.length_squared() < 0.0001:
			pole = Vector3.RIGHT
		pole = pole.normalized()
		var knee_new: Vector3 = hip + u * a + pole * h
		var ankle_new: Vector3 = hip + u * d
		var q1: Quaternion = Quaternion((knee - hip).normalized(), (knee_new - hip).normalized())
		var gu_new: Basis = Basis(q1) * gu
		var q2: Quaternion = Quaternion((q1 * (ankle - knee)).normalized(), (ankle_new - knee_new).normalized())
		var gl_new: Basis = Basis(q2) * Basis(q1) * gl
		sk.set_bone_global_pose(bu, Transform3D(gu_new, hip))
		sk.force_update_all_bone_transforms()
		sk.set_bone_global_pose(bl, Transform3D(gl_new, knee_new))
		sk.force_update_all_bone_transforms()
		sk.set_bone_global_pose(bf, Transform3D(gf, ankle_new))
		sk.force_update_all_bone_transforms()
		for bone: int in [bu, bl, bf]:
			out[sk.get_bone_name(bone)] = sk.get_bone_pose_rotation(bone)
	return out


## Mocap shoulders arrive shrugged and rolled forward (a different body's
## clavicle rest), which reads as shoulder pads. Each clavicle keeps only
## SHOULDER_KEEP of its motion, measured against where Idle holds it.
const SHOULDER_KEEP: float = 0.3

static func _calm_shoulders() -> void:
	var idle: Animation = _library.get_animation("Idle")
	for clip: String in CLIPS:
		# the retargeted clips carry the CMU clavicles as recorded, without the shrug the import retarget added
		if not CLIPS[clip][3] or not _library.has_animation(clip) or (students and mocap_retarget and clip in RETARGETED):
			continue
		var anim: Animation = _library.get_animation(clip)
		for t in anim.get_track_count():
			var path: String = str(anim.track_get_path(t))
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D or not path.to_lower().contains("shoulder"):
				continue
			var ref_track: int = idle.find_track(anim.track_get_path(t), Animation.TYPE_ROTATION_3D)
			if ref_track < 0:
				continue
			var rest: Quaternion = idle.track_get_key_value(ref_track, 0)
			for k in anim.track_get_key_count(t):
				var q: Quaternion = anim.track_get_key_value(t, k)
				anim.track_set_key_value(t, k, rest.slerp(q, SHOULDER_KEEP))


## Rebuilds the RETARGETED clips for the campus student from the CMU files.
static func _retarget_mocap(sources: Dictionary) -> void:
	var student: Node = (load(STUDENT) as PackedScene).instantiate()
	var sk: Skeleton3D = find_skeleton(student)
	for clip: String in RETARGETED:
		if not _library.has_animation(clip):
			continue
		var spec: Array = CLIPS[clip]
		var src: Node = sources[spec[0]]
		var cmu_player: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
		if clip == "SwipeCMU":
			# The exported GLB has its own node paths; the court retarget uses the
			# shared student skeleton paths, so keep only the retargeted tracks.
			var target: Animation = _library.get_animation(clip)
			for t in range(target.get_track_count() - 1, -1, -1):
				target.remove_track(t)
			target.length = cmu_player.get_animation(spec[1]).length
		Retarget.apply(_library.get_animation(clip), find_skeleton(src), cmu_player.get_animation(spec[1]), sk)
		if clip == "JumpShot":
			_limit_release_twist(_library.get_animation(clip), sk)
	student.free()


## Retargeted release can roll the nearly straight shooting arm beyond
## its shoulder range. Transfer excess axial twist to the forearm at the
## same key so elbow, wrist and hand keep their recorded world positions.
static func _limit_release_twist(clip: Animation, sk: Skeleton3D) -> void:
	var upper := sk.find_bone("RightUpperArm")
	var lower := sk.find_bone("RightLowerArm")
	var chest := sk.find_bone("UpperChest")
	var u := clip.find_track(NodePath("%GeneralSkeleton:RightUpperArm"), Animation.TYPE_ROTATION_3D)
	var l := clip.find_track(NodePath("%GeneralSkeleton:RightLowerArm"), Animation.TYPE_ROTATION_3D)
	if mini(u, l) < 0 or mini(upper, mini(lower, chest)) < 0:
		return
	var tracks := Retarget._tracks_by_bone(clip)
	var axis := sk.get_bone_rest(lower).origin.normalized()
	var rest := (sk.get_bone_global_rest(chest).basis.inverse() * sk.get_bone_global_rest(upper).basis).orthonormalized()
	for key in clip.track_get_key_count(u):
		var time := clip.track_get_key_time(u, key)
		var other := clip.track_find_key(l, time, Animation.FIND_MODE_EXACT)
		if other < 0:
			continue
		var pose := Retarget._pose_globals(sk, clip, tracks, time)
		var current: Basis = (pose[chest].basis.inverse() * pose[upper].basis).orthonormalized()
		var q := (rest.inverse() * current).get_rotation_quaternion()
		var roll := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)
		var excess := roll - clampf(roll, -deg_to_rad(90.0), deg_to_rad(90.0))
		if absf(excess) < 0.0001:
			continue
		var transfer := Quaternion(axis, excess)
		clip.track_set_key_value(u, key, (clip.track_get_key_value(u, key) as Quaternion) * transfer.inverse())
		clip.track_set_key_value(l, other, transfer * (clip.track_get_key_value(l, other) as Quaternion))


## Adapt the retargeted CMU 56_04 reach as linked joints. The torso and free arm
## start from the student's actual Idle pose; only the active arm uses the
## source chain. This prevents a source bend or guard pose from becoming the
## court's neutral back/off-hand pose. The animation has no hand-space target.
static func _adapt_swipe_mocap(source: Animation) -> Animation:
	const DURATION: float = 1.40
	const SOURCE_START: float = 0.80
	const SOURCE_CONTACT: float = 1.04
	const CONTACT: float = 0.26
	const RECOVER_START: float = 1.20
	var result := Animation.new()
	result.length = DURATION
	result.loop_mode = Animation.LOOP_NONE
	var source_tracks: Dictionary = {}
	for track in source.get_track_count():
		if source.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone: String = str(source.track_get_path(track).get_concatenated_subnames())
		if bone in ["LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
			"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
			"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
			"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]:
			source_tracks[bone] = track
	if source.length < 0.1 or source_tracks.is_empty() or not source_tracks.has("Hips"):
		push_error("SwipeCMU source does not contain a usable full-body reach segment")
		return result
	var guard: Animation = _library.get_animation("SlideR")
	var idle: Animation = _library.get_animation("Idle")
	var free_prefix: String = "Left"
	var result_tracks: Dictionary = {}
	var student: Node = (load(STUDENT) as PackedScene).instantiate()
	var sk: Skeleton3D = find_skeleton(student)
	var guard_arms: Array[String] = ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
		"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]
	var idle_pose: Array = _pose_with_overlay(sk, idle, null, 0.0, [])
	var guard_pose: Array = _pose_with_overlay(sk, idle, guard, 0.20, guard_arms)
	var baseline_pose: Array = idle_pose
	var baseline_locals: Dictionary = {}
	for bone: String in source_tracks:
		var bone_index: int = sk.find_bone(bone)
		if bone_index < 0:
			continue
		var parent_index: int = sk.get_bone_parent(bone_index)
		# The swiping arm starts from the defensive guard. The opposite arm
		# starts from Idle: SlideR itself folds that hand across the shirt.
		var pose: Array = guard_pose if bone.begins_with("Right") else idle_pose
		var global_q: Quaternion = (pose[bone_index] as Transform3D).basis.get_rotation_quaternion()
		var parent_q: Quaternion = (pose[parent_index] as Transform3D).basis.get_rotation_quaternion() if parent_index >= 0 else Quaternion.IDENTITY
		baseline_locals[bone] = (parent_q.inverse() * global_q).normalized()
	for bone: String in source_tracks:
		result_tracks[bone] = Retarget._track(result, Animation.TYPE_ROTATION_3D, bone)
	var frames: int = maxi(2, roundi(DURATION * Retarget.FPS) + 1)
	var sample_times := PackedFloat32Array()
	for frame in frames:
		var time: float = minf(DURATION, float(frame) / Retarget.FPS)
		var source_time := SOURCE_START + time * (SOURCE_CONTACT - SOURCE_START) / CONTACT if time <= CONTACT else lerpf(SOURCE_CONTACT, source.length, (time - CONTACT) / (DURATION - CONTACT))
		sample_times.append(source_time)
		var recovery: float = smoothstep(RECOVER_START, DURATION, time)
		var hips_track: int = int(source_tracks["Hips"])
		var hips_base: Quaternion = baseline_locals.get("Hips", Quaternion.IDENTITY)
		var hips_delta: Quaternion = hips_base.inverse() * source.rotation_track_interpolate(hips_track, source_time)
		# Use the CMU pelvis turn as the timing curve, then distribute a small,
		# capped axial response up the torso chain. Do not copy its pitch or roll:
		# those rotations are what were breaking the shirt and the idle back pose.
		var body_turn: float = clampf(hips_delta.get_euler().y, -1.0, 1.0)
		for bone: String in source_tracks:
			var src_track: int = int(source_tracks[bone])
			var free_arm_bone: bool = bone.begins_with(free_prefix) and bone in guard_arms
			# The source's off hand folds across the shirt. Keep that arm in its
			# own idle joint pose; it still follows the turning torso as a connected
			# limb, but the mocap cannot pull it across the chest or waist.
			var baseline: Quaternion = baseline_locals.get(bone, source.rotation_track_interpolate(src_track, 0.0))
			if bone in ["Hips", "Spine", "Chest", "UpperChest"]:
				# Keep the spine straight by construction: only local vertical-axis
				# turns enter this chain, with less motion at the pelvis and gradual
				# contribution through the chest and shoulder base.
				var body_gain: float = 0.08 if bone == "Hips" else (0.12 if bone == "Spine" else (0.16 if bone == "Chest" else 0.22))
				var q: Quaternion = (baseline * Quaternion(Vector3.UP, body_turn * body_gain)).slerp(baseline, recovery)
				result.rotation_track_insert_key(int(result_tracks[bone]), time, q)
				continue
			if bone.ends_with("Leg") or bone.ends_with("Foot"):
				# Carry the recorded step relative to the defender's stance.
				var initial := source.rotation_track_interpolate(src_track, SOURCE_START)
				var step := initial.inverse() * source.rotation_track_interpolate(src_track, source_time)
				result.rotation_track_insert_key(int(result_tracks[bone]), time, (baseline * step).slerp(baseline, recovery))
				continue
			if free_arm_bone:
				var q: Quaternion = baseline
				result.rotation_track_insert_key(int(result_tracks[bone]), time, q)
				continue
			elif bone == "Neck" or bone == "Head":
				result.rotation_track_insert_key(int(result_tracks[bone]), time, baseline)
				continue
			var source_q: Quaternion = source.rotation_track_interpolate(src_track, source_time)
			# Preserve the CMU joint chain as captured. Blending shoulder motion
			# down while retaining more elbow/wrist motion was the mechanical,
			# whip-like failure: all active arm joints now share one source curve.
			var q: Quaternion = source_q.slerp(baseline, recovery)
			result.rotation_track_insert_key(int(result_tracks[bone]), time, q)
	# Keep the head facing its guard direction as the source torso rotates. The
	# source neck/head keys are not trusted to counter-rotate this target rig.
	var overlay_bones: Array[String] = []
	for bone: String in source_tracks:
		overlay_bones.append(bone)
	var recorded_tracks := Retarget._tracks_by_bone(source)
	var left_shoulder := sk.find_bone("LeftUpperArm")
	var right_shoulder := sk.find_bone("RightUpperArm")
	var contact_pose := Retarget._pose_globals(sk, source, recorded_tracks, SOURCE_CONTACT)
	var captured_reach: Vector3 = contact_pose[sk.find_bone("RightHand")].origin - contact_pose[right_shoulder].origin
	var outward: Vector3 = idle_pose[right_shoulder].origin - idle_pose[left_shoulder].origin
	outward.y = 0.0
	outward = outward.normalized()
	# Orient the captured stroke into the ball lane once. The entire arm
	# then follows this fixed frame; the hand never chases a target.
	var lane := (Vector3.UP.cross(outward) + outward * 0.48 + Vector3.DOWN * 1.50).normalized()
	var stroke_frame := Quaternion(captured_reach.normalized(), lane)
	for frame in frames:
		var time: float = minf(DURATION, float(frame) / Retarget.FPS)
		# Express the two recorded segments in the animated parent frames.
		var sample_time := sample_times[frame]
		var recorded := Retarget._pose_globals(sk, source, recorded_tracks, sample_time)
		var posed := _pose_with_overlay(sk, idle, result, time, overlay_bones)
		var parent_rot: Quaternion = posed[sk.get_bone_parent(right_shoulder)].basis.get_rotation_quaternion()
		for pair: Array in [["RightUpperArm", "RightLowerArm"], ["RightLowerArm", "RightHand"]]:
			var joint := sk.find_bone(pair[0])
			var child := sk.find_bone(pair[1])
			var neutral: Quaternion = baseline_locals[pair[0]]
			var axis := sk.get_bone_rest(child).origin.normalized()
			var direction: Vector3 = stroke_frame * (recorded[child].origin - recorded[joint].origin).normalized()
			var swing := Quaternion((neutral * axis).normalized(), (parent_rot.inverse() * direction).normalized())
			var local := (swing * neutral).normalized()
			parent_rot = parent_rot * local
			result.track_set_key_value(int(result_tracks[pair[0]]), frame, local.slerp(neutral, smoothstep(RECOVER_START, DURATION, time)))
		for bone: String in ["Neck", "Head"]:
			var index: int = sk.find_bone(bone)
			var parent: int = sk.get_bone_parent(index)
			var pose: Array = _pose_with_overlay(sk, idle, result, time, overlay_bones)
			var parent_q: Quaternion = (pose[parent] as Transform3D).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
			var global_q: Quaternion = (baseline_pose[index] as Transform3D).basis.get_rotation_quaternion()
			result.track_set_key_value(int(result_tracks[bone]), frame, (parent_q.inverse() * global_q).normalized())
	student.free()
	return result


## Mirror the retargeted source reach across the character's sagittal plane.
static func _mirror_swipe(source: Animation) -> Animation:
	var anim: Animation = source.duplicate()
	for track in anim.get_track_count():
		var path: String = str(anim.track_get_path(track))
		if path.contains("Left"):
			path = path.replace("Left", "__SWIPE_SIDE__").replace("Right", "Left").replace("__SWIPE_SIDE__", "Right")
		elif path.contains("Right"):
			path = path.replace("Right", "Left")
		anim.track_set_path(track, NodePath(path))
		if anim.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		for key in anim.track_get_key_count(track):
			var q: Quaternion = anim.track_get_key_value(track, key)
			anim.track_set_key_value(track, key, Quaternion(q.x, -q.y, -q.z, q.w))
	return anim


## Mirroring the active-side mocap also mirrors its neutral off arm. Re-anchor
## that arm on the target student's actual idle pose, which need not be a
## mathematically perfect mirror of the other side.
static func _reset_swipe_free_arm_to_idle(anim: Animation, side: String) -> void:
	var student: Node = (load(STUDENT) as PackedScene).instantiate()
	var sk: Skeleton3D = find_skeleton(student)
	var idle: Animation = _library.get_animation("Idle")
	var pose: Array = _pose_with_overlay(sk, idle, null, 0.0, [])
	var tracks: Dictionary = Retarget._tracks_by_bone(anim)
	for suffix: String in ["Shoulder", "UpperArm", "LowerArm", "Hand"]:
		var bone: String = side + suffix
		var index: int = sk.find_bone(bone)
		if index < 0 or not tracks.has(bone) or not tracks[bone].has(Animation.TYPE_ROTATION_3D):
			continue
		var parent: int = sk.get_bone_parent(index)
		var global_q: Quaternion = (pose[index] as Transform3D).basis.get_rotation_quaternion()
		var parent_q: Quaternion = (pose[parent] as Transform3D).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		var local_q: Quaternion = (parent_q.inverse() * global_q).normalized()
		var track: int = int((tracks[bone] as Dictionary)[Animation.TYPE_ROTATION_3D])
		for key in anim.track_get_key_count(track):
			anim.track_set_key_value(track, key, local_q)
	student.free()

## Evaluate a base animation and overlay selected local rotation tracks on the
## same student skeleton. This preserves the actual parent frame when checking
## the retargeted chain and when constructing its mirrored version.
static func _pose_with_overlay(sk: Skeleton3D, base: Animation, overlay: Animation,
		time: float, overlay_bones: Array) -> Array:
	var base_tracks: Dictionary = Retarget._tracks_by_bone(base)
	var overlay_tracks: Dictionary = Retarget._tracks_by_bone(overlay) if overlay != null else {}
	var out: Array = []
	for i in sk.get_bone_count():
		var name: String = str(sk.get_bone_name(i))
		var rest: Transform3D = sk.get_bone_rest(i)
		var pos: Vector3 = rest.origin
		var rot: Quaternion = rest.basis.get_rotation_quaternion()
		var scl: Vector3 = rest.basis.get_scale()
		var base_bone: Dictionary = base_tracks.get(name, {})
		if base_bone.has(Animation.TYPE_POSITION_3D):
			pos = base.position_track_interpolate(base_bone[Animation.TYPE_POSITION_3D], time)
		if base_bone.has(Animation.TYPE_ROTATION_3D):
			rot = base.rotation_track_interpolate(base_bone[Animation.TYPE_ROTATION_3D], time)
		if base_bone.has(Animation.TYPE_SCALE_3D):
			scl = base.scale_track_interpolate(base_bone[Animation.TYPE_SCALE_3D], time)
		if name in overlay_bones and overlay_tracks.has(name):
			var overlay_bone: Dictionary = overlay_tracks[name]
			if overlay_bone.has(Animation.TYPE_POSITION_3D):
				pos = overlay.position_track_interpolate(overlay_bone[Animation.TYPE_POSITION_3D], time)
			if overlay_bone.has(Animation.TYPE_ROTATION_3D):
				rot = overlay.rotation_track_interpolate(overlay_bone[Animation.TYPE_ROTATION_3D], time)
		var local := Transform3D(Basis(rot).scaled(scl), pos)
		var parent: int = sk.get_bone_parent(i)
		out.append((out[parent] as Transform3D) * local if parent >= 0 else local)
	return out


static func _get_skin_shader() -> Shader:
	if _skin_shader != null:
		return _skin_shader
	_skin_shader = Shader.new()
	_skin_shader.code = """
shader_type spatial;
uniform sampler2D skin_tex : source_color;
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform vec4 shoes : source_color = vec4(1.0);
uniform vec2 hair_mask = vec2(0.0);
uniform float definition = 0.3;  // how much of the painted muscle shading shows
uniform vec4 hair_color : source_color = vec4(0.08, 0.07, 0.06, 1.0);
void fragment() {
	vec3 skin = texture(skin_tex, UV).rgb;
	// Keep the painted shading, swap the hue.
	float shade = mix(1.0, clamp(dot(skin, vec3(0.333)) * 2.2, 0.35, 1.25), definition);
	vec3 base = mix(skin * mix(1.0, shade, 0.0), skin_tint.rgb * shade, 0.75 + 0.25 * (1.0 - definition));
	base = mix(base, shoes.rgb, step(0.5, COLOR.b));
	// Scalp under the hair takes the hair colour, so nothing bald shows through.
	float scalp = clamp(step(0.5, COLOR.r) * hair_mask.x + step(0.5, COLOR.g) * hair_mask.y, 0.0, 1.0);
	base = mix(base, hair_color.rgb, scalp);
	ALBEDO = base;
	ROUGHNESS = 0.85;
}
"""
	return _skin_shader


static func _get_cloth_shader() -> Shader:
	if _cloth_shader != null:
		return _cloth_shader
	_cloth_shader = Shader.new()
	_cloth_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 jersey : source_color = vec4(1.0);
uniform vec4 shorts : source_color = vec4(1.0);
void fragment() {
	ALBEDO = mix(shorts.rgb, jersey.rgb, step(0.5, COLOR.r));
	ROUGHNESS = 0.95;
}
"""
	return _cloth_shader


## The library's jog holds the forearms level and swings the upper arms
## stiffly behind. The CMU run has a real arm pump, so the jog borrows its
## arm tracks, shifted so each arm swings against the same leg as it does there.
static func _borrow_run_arms(target: String) -> void:
	if not _library.has_animation(target) or not _library.has_animation("Run"):
		return
	var run: Animation = _library.get_animation("Run")
	var dst: Animation = _library.get_animation(target)
	var shift: float = float(CLIP_STRIKE["Run"]) / run.length - float(CLIP_STRIKE[target]) / dst.length
	const STEPS: int = 30
	for t in dst.get_track_count():
		var path: String = str(dst.track_get_path(t))
		if dst.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		if not (path.ends_with("UpperArm") or path.ends_with("LowerArm") or path.ends_with("Hand")):
			continue
		var rt: int = run.find_track(dst.track_get_path(t), Animation.TYPE_ROTATION_3D)
		if rt < 0:
			continue
		for k in range(dst.track_get_key_count(t) - 1, -1, -1):
			dst.track_remove_key(t, k)
		for i in STEPS + 1:
			var u: float = float(i) / STEPS
			dst.rotation_track_insert_key(t, u * dst.length, run.rotation_track_interpolate(rt, fposmod((u + shift) * run.length, run.length)))


## Pass, Reach and Clap are upper-body overlays whose hands the game places
## with IK; the library clips they came from stoop and push. Each becomes a
## short hold of Idle's upright pose, so only the IK moves the arms.
static func _neutral_upper(clip: String) -> void:
	if not _library.has_animation("Idle"):
		return
	var anim: Animation = _library.get_animation("Idle").duplicate()
	anim.length = 0.6
	anim.loop_mode = Animation.LOOP_NONE
	if _library.has_animation(clip):
		_library.remove_animation(clip)
	_library.add_animation(clip, anim)
