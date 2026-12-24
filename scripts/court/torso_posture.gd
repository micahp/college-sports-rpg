extends SkeletonModifier3D
## Several clips arrive with the whole torso folded far forward, on every
## body. Each frame this measures how far the line from hips to neck leans
## from vertical and eases the excess back: up to FREE degrees are left alone
## (an athletic lean, a defensive crouch), anything beyond is compressed to
## KEEP of itself. The turn is about the Spine bone, so the legs and hips
## are untouched.

const FREE: float = 6.0
const KEEP: float = 0.27

var _hips: int = -1
var _spine: int = -1
var _neck: int = -1
# Only ordinary locomotion owns this alignment. Actions retain their clip gaze.
var head_alignment: float = 0.0
const NECK_FREE := deg_to_rad(12.0)
const HEAD_FREE := deg_to_rad(10.0)
const MAX_ALIGNMENT := deg_to_rad(30.0)
var last_raw: float = 0.0
var last_out: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if _hips < 0:
		_hips = sk.find_bone("Hips")
		_spine = sk.find_bone("Spine")
		_neck = sk.find_bone("Neck")
		if _hips < 0 or _spine < 0 or _neck < 0:
			_hips = -2
			return
	if _hips < 0:
		return
	var from: Vector3 = sk.get_bone_global_pose(_spine).origin
	var line: Vector3 = sk.get_bone_global_pose(_neck).origin - from
	if line.length() < 0.001:
		return
	# Limit the full lean vector, not only forward/back pitch. Defensive clips
	# also roll the trunk sideways; leaving that axis untouched makes the shirt
	# collapse and swell as the pelvis turns under the shoulders.
	var line_dir: Vector3 = line.normalized()
	var raw: float = rad_to_deg(line_dir.angle_to(Vector3.UP))
	last_raw = raw
	var out: float = raw
	if raw > FREE:
		out = FREE + (raw - FREE) * KEEP
	last_out = out
	var turn: float = deg_to_rad(raw - out)
	if absf(turn) >= 0.0005:
		var pose: Transform3D = sk.get_bone_global_pose(_spine)
		var axis: Vector3 = line_dir.cross(Vector3.UP).normalized()
		if axis.length_squared() >= 0.001:
			_rotate(sk, _spine, Basis(axis, turn) * pose.basis)
	if head_alignment > 0.0:
		_align_head(sk)


# The trunk straightening also rotates its descendants. Limit excessive
# neck bend from rest and keep the skull approximately level, without
# erasing axial gaze or translating bones/changing their lengths or scale.
func _align_head(sk: Skeleton3D) -> void:
	var head := sk.find_bone("Head")
	if head < 0:
		return
	var neck_pose := sk.get_bone_global_pose(_neck)
	var head_pose := sk.get_bone_global_pose(head)
	var rest_dir := (sk.get_bone_global_rest(head).origin - sk.get_bone_global_rest(_neck).origin).normalized()
	var neck_dir := (head_pose.origin - neck_pose.origin).normalized()
	var neck_turn := _limit_swing(neck_dir, rest_dir, NECK_FREE)
	_rotate(sk, _neck, neck_turn * neck_pose.basis)
	head_pose = sk.get_bone_global_pose(head)
	var head_up := (head_pose.basis * sk.get_bone_global_rest(head).basis.inverse() * Vector3.UP).normalized()
	_rotate(sk, head, _limit_swing(head_up, Vector3.UP, HEAD_FREE) * head_pose.basis)


func _limit_swing(actual: Vector3, neutral: Vector3, free: float) -> Basis:
	var excess := clampf(actual.angle_to(neutral) - free, 0.0, MAX_ALIGNMENT)
	var axis := actual.cross(neutral)
	if excess <= 0.0001 or axis.length_squared() <= 0.000001:
		return Basis.IDENTITY
	return Basis(axis.normalized(), excess * head_alignment)


func _rotate(sk: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := sk.get_bone_parent(bone)
	var parent_basis := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * basis).get_rotation_quaternion())
	sk.force_update_bone_child_transform(bone)
