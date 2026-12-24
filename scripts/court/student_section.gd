extends RefCounted
## Use the campus students in shared poses. Only the small set of templates
## needs skinning, independent of the number of people in the bleachers.
const MODELS := ["male_shirt","female_casual","male_longsleeve","female_tanktop","male_casual","female_alternative"]
const COLORS := ["16335d","ffb524","fff0df","f6bf36","23263f","b33842","32649a"]
const TONES := ["brown","light","deep","tan"]
const STYLES := 18
static var poses: Array[ArrayMesh] = []

static func build(root: Node3D, positions: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var groups := {}
	for p in positions:
		var style := rng.randi_range(0,STYLES-1)
		var direction := Vector3(0,0,clampf(p.z,-7,7)) - p
		var yaw := atan2(direction.x,direction.z) + rng.randf_range(-0.21,0.21)
		var size := rng.randf_range(0.88,1.02)
		if not groups.has(style):
			groups[style] = []
		groups[style].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),p))
	if poses.is_empty():
		for i in STYLES:
			poses.append(_pose(root,i))
	for style: int in groups:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.use_colors = true
		batch.mesh = poses[style]
		batch.instance_count = groups[style].size()
		for i in batch.instance_count:
			batch.set_instance_color(i,Color.WHITE)
			batch.set_instance_transform(i,groups[style][i])
			batch.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),1))
		var section := MultiMeshInstance3D.new()
		section.name = "Fans%d" % style
		section.multimesh = batch
		section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(section)

static func _pose(root: Node3D, i: int) -> ArrayMesh:
	var key: String = MODELS[i % MODELS.size()]
	var body := CharacterAppearance.build(key, {
		"Shirt": Color(COLORS[i%7]), "Skin":CharacterAppearance.SKIN_TONES[TONES[(i*3+i/6)%4]],
		"Hair":Color(["271d1a","593025","19131a","976543"][i%4]), "Pants":Color("283352")})
	root.add_child(body)
	var player: AnimationPlayer = body.get_node("AnimationPlayer")
	var action := "Idle" if i%3 == 0 else "Sitting"
	player.play("HumanArmature|%s_%s" % [CharacterAppearance.anim_prefix(key),action])
	player.seek(0.75,true)
	player.advance(0.13+0.06*i)
	var rig := CharacterAppearance.find_skeleton(body)
	rig.force_update_all_bone_transforms()
	var mesh := CharacterAppearance.find_mesh(body)
	var skin := mesh.skin
	var bind: Array[Transform3D] = []
	var model_space := root.global_transform.affine_inverse() * rig.global_transform
	for n in skin.get_bind_count():
		var bone := skin.get_bind_bone(n)
		if bone < 0:
			bone = rig.find_bone(skin.get_bind_name(n))
		bind.append(model_space * rig.get_bone_global_pose(bone) * skin.get_bind_pose(n))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for j in mesh.mesh.get_surface_count():
		var a := mesh.mesh.surface_get_arrays(j)
		var color := (mesh.get_active_material(j) as StandardMaterial3D).albedo_color
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var stride := weights.size()/v.size()
		for k in v.size():
			var point := Vector3.ZERO
			var normal := Vector3.ZERO
			for slot in stride:
				var idx := k*stride+slot
				if weights[idx] <= 0.0:
					continue
				var t := bind[bones[idx]]
				point += (t*v[k]) * weights[idx]
				normal += (t.basis*normals[k]) * weights[idx]
			surface.set_color(color)
			surface.set_normal(normal.normalized())
			surface.add_vertex(point)
		for idx: int in a[Mesh.ARRAY_INDEX]:
			surface.add_index(base+idx)
		base += v.size()
	body.free()
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://scripts/court/student_section.gdshader")
	surface.set_material(cloth)
	return surface.commit()
