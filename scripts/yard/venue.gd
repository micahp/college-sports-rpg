extends "res://scripts/court/court_arena.gd"
## Same playing dimensions, line geometry and rim transforms as the league.
func _box(center: Vector3, size: Vector3, color: Color, roughness: float = 0.8) -> MeshInstance3D:
	if size.z > 30.0:
		color = Color("162745")
	elif size.z > 27.9 and size.x > 14.9:
		color = Color("237d86")
		roughness = 0.94
	elif size.y < 0.02 and size.x > 4.8 and size.z > 5.0:
		color = Color("cc4824")
		roughness = 0.94
	return super(center, size, color, roughness)


func _place(path: String, pos: Vector3, yaw := 0.0, factor := 1.0) -> Node3D:
	var n: Node3D = (load("res://"+path) as PackedScene).instantiate()
	n.position = pos
	n.rotation_degrees.y = yaw
	n.scale *= factor
	_root.add_child(n)
	return n


func _stands() -> void:
	var env: WorldEnvironment = _root.find_children("*","WorldEnvironment",false,false)[0]
	var e := env.environment
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.background_color = Color("ffdbab")
	e.ambient_light_color = Color("c6d4f6")
	e.ambient_light_energy = 0.86
	e.fog_enabled = true
	e.fog_density = 0.0032
	e.fog_light_color = Color("ffdbba")
	e.fog_light_energy = 0.65
	var sun: DirectionalLight3D = _root.find_children("*","DirectionalLight3D",false,false)[0]
	sun.rotation_degrees = Vector3(-32, -137, 0)
	sun.light_color = Color("ffdfb3")
	sun.light_energy = 1.26
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 37
	sun.shadow_opacity = 0.72
	sun.shadow_bias = 0.08
	_box(Vector3(0,-.16,0),Vector3(100,.1,100),Color("8d994a"))
	_place("scenes/world3d/env/rec_center.tscn",Vector3(0,0,-28))
	_place("assets/city/Building_Medium_2_001.gltf", Vector3(-17,0,17), 142)
	_place("assets/city/Building_Small_1.gltf", Vector3(0,0,25), 180)
	for j in 6:
		_place("assets/nature/CommonTree_%d.gltf" % (1+j%4),Vector3(-15+j*4.7,0,17+j%2*2),j*33,1.65)
		_place("assets/nature/CommonTree_2.gltf",Vector3(-12,0,3+j*2.8),j*73,1.5)
	for s: float in [-1.,1.]:
		_place("assets/city/Building_Medium_2_001.gltf",Vector3(s*19,0,-10),-s*90)
		_place("assets/city/Building_Small_1.gltf",Vector3(s*16,0,-27),-s*22)
		for i in 4:
			_place("assets/nature/CommonTree_%d.gltf" % (i+1),Vector3(s*(12+i*.42),0,-20+i*7),i*67,1.48)
		_place("assets/nature/CommonTree_3.gltf", Vector3(s*6.2,0,-21),s*22,1.57)
		for i in 4:
			_place("scenes/world3d/env/pole_banner.tscn",Vector3(s*9.15,0,-14+i*6.6),0,1.33)
		for i in 3:
			_place("assets/props/Bench.glb",Vector3(s*9.7,0,-11+i*6.4),-s*90)
		for i in 9:
			_place("assets/nature/Bush_Common.gltf",Vector3(s*(2+i*1.31),0,-19),i*68,1.1)
		for i in 9:
			var fan := preload("res://scenes/world3d/student.tscn").instantiate()
			fan.model_key = ["male_shirt","female_casual","male_longsleeve","female_tanktop"][i%4]
			fan.activity = 3
			fan.phase_offset = float(i)*.11
			fan.shirt_color = [Color("f6ad2f"),Color("282f54"),Color("ee7556"),Color("fff1d9")][i%4]
			fan.skin_tone = ["deep","light","tan","brown"][i%4]
			fan.position = Vector3(s*8.53,0,-13.3+i*1.5)
			fan.rotation_degrees.y = -s*80
			if i>5:
				fan.position = Vector3(s*(2.6+(i-6)*1.19),0,-16.92)
				fan.rotation.y = 0
			_root.add_child(fan)
	var badge := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(3.54,3.54)
	badge.mesh = disc
	var crest := mat(Color.WHITE)
	crest.albedo_texture = preload("res://assets/yard/mark.svg")
	crest.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	badge.material_override = crest
	badge.position.y = .028
	_root.add_child(badge)
	for side: float in [-1.,1.]:
		var text := Label3D.new()
		text.text = "N O R T H   V A L L E Y   S T A T E"
		text.font_size = 96
		text.pixel_size = .0068
		text.outline_size = 0
		text.modulate = Color("ffce78")
		text.position = Vector3(0,.026,side*14.94)
		text.rotation.x = -PI/2
		_root.add_child(text)
