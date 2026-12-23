extends RefCounted
## Reshape the garment surfaces in bind space, leaving the original weights,
## bind poses, shoe sole height and modifier stack intact. Male_Casual FBX
## stores the unscaled vertices Z-up. UV2 carries the flat pattern to the dye.
const DYE = preload("res://scripts/yard/kit.gdshader")
const NUMBERS := [11, 4, 12, 23, 34, 3, 24, 21, 14, 32]

static func fit(actor: Node3D, index: int) -> void:
	var body := CharacterAppearance.find_mesh(actor.get_node("Model"))
	var source := body.mesh
	var cut := ArrayMesh.new()
	var mats: Array[Material] = []
	for i in source.get_surface_count():
		var part := source.surface_get_material(i).resource_name
		var mat := body.get_active_material(i)
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var pattern := PackedVector2Array()
		for k in points.size():
			var p := points[k] * 1000.0
			var lateral := absf(p.x)
			var printed := Vector2(p.x, p.z)
			match part:
				"Shirt":
					# Reverse the back print only. The toes point along negative Y.
					if p.y > 0.0:
						printed.x *= -1.0
					p.x *= 1.0 + 0.082 * (1.0 - smoothstep(4.0, 8.0, lateral))
					p.y *= 1.09
				"Pants":
					p.x *= 1.11
					p.y *= 1.08
				"Skin":
					# Calf and arm volume taper back to the same wrist and ankle.
					if p.z < 17.0:
						var muscle := 0.27 * smoothstep(3.0, 8.0, p.z)
						p.x += (p.x - signf(p.x)*2.9)*muscle
						p.y *= 1.0 + muscle
					elif lateral > 8.0:
						var muscle := 0.22 * (1.0 - smoothstep(13.0, 21.0, lateral))
						p.z += (p.z - 38.5)*muscle
						p.y *= 1.0 + muscle
				"Hair":
					var lift := smoothstep(44.4, 47.9, p.z)
					p.x *= 1.0 + 0.20*lift
					p.y *= 1.0 + 0.16*lift
					p.z += lift * [1.45, 0.0, 0.84, 0.36][index % 4]
				"Eyes":
					if p.z < 2.0:
						printed.x = p.y
						p.y *= 1.07
						p.z *= 1.16
						p.x += (p.x-signf(p.x)*2.94)*0.12
			pattern.append(printed)
			points[k] = p * 0.001
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_TEX_UV2] = pattern
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if data[Mesh.ARRAY_BONES].size() == 8*points.size() else 0
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, flags)
		cut.surface_set_material(i, source.surface_get_material(i))
		var dye := ShaderMaterial.new()
		dye.shader = DYE
		dye.set_shader_parameter("panel", ["Shirt","Pants","Socks","Skin","Eyes","Hair"].find(part))
		dye.set_shader_parameter("base", (mat as StandardMaterial3D).albedo_color)
		dye.set_shader_parameter("away", index >= 5)
		dye.set_shader_parameter("number", NUMBERS[index])
		mats.append(dye)
	body.mesh = cut
	for i in mats.size():
		body.set_surface_override_material(i, mats[i])
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
