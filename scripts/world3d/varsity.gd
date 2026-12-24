extends RefCounted
## Original skinned mesh. Sections are ordered along the limb in metres.
## Only the normalized T-pose skeleton and motion clips come from the asset library.
const NAVY = Color("172243")
const GOLD = Color("ffb31e")
const WHITE = Color("fff4db")
const SKIN = Color("914f34")
const HAIR = Color("24181c")
const RUBBER = Color("272138")
var court := false
var physique: String = "Athletic"
var sk: Skeleton3D
var st := SurfaceTool.new()
var vertices := 0

func build(build_type: String = "Athletic") -> Node3D:
	physique = build_type
	var root := Node3D.new()
	root.name = "Varsity"
	var source := (load("res://assets/court/player.glb") as PackedScene).instantiate()
	sk = source.find_children("*","Skeleton3D",true,false)[0]
	sk.get_parent().remove_child(sk)
	for node in sk.get_children():
		node.free()
	source.free()
	root.add_child(sk)
	sk.owner = root
	sk.unique_name_in_owner = true
	_skin()
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	root.add_child(anim)
	var lib := AnimationLibrary.new()
	var clips := (load("res://assets/court/ual_standard.glb") as PackedScene).instantiate()
	var player: AnimationPlayer = clips.find_children("*","AnimationPlayer",true,false)[0]
	for key: String in ["Idle","Walk","Idle_Talking","Jump","Interact"]:
		var clip := player.get_animation(key).duplicate() as Animation
		clip.loop_mode = Animation.LOOP_NONE if key in ["Jump","Interact"] else Animation.LOOP_LINEAR
		# UAL points forward 30 degrees down at the skull and shoe on
		# this normalized bind pose. Rebase those tracks before blending.
		for t in clip.get_track_count():
			var bone := str(clip.track_get_path(t)).get_slice(":",1)
			if clip.track_get_type(t) != Animation.TYPE_ROTATION_3D or bone not in ["Head","LeftFoot","RightFoot"]:
				continue
			var rest := sk.get_bone_global_rest(sk.find_bone(bone)).basis
			var axis := rest.inverse() * Vector3.RIGHT
			var correction := Quaternion(axis.normalized(),deg_to_rad(-29.0))
			for k in clip.track_get_key_count(t):
				clip.track_set_key_value(t,k,clip.track_get_key_value(t,k)*correction)
		lib.add_animation(key,clip)
	var body := (load("res://assets/court/run.glb") as PackedScene).instantiate()
	var bank: AnimationPlayer = body.find_children("*","AnimationPlayer",true,false)[0]
	var gait := bank.get_animation("run").duplicate() as Animation
	gait.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("run",gait)
	body.free()
	clips.free()
	anim.add_animation_library("",lib)
	return root

# [axis coordinate, width, depth, depth offset, bone, fabric to next row, optional other bone, weight]
func _cut(rows: Array, x := 0.0, side := 0, count := 16) -> void:
	for r in range(rows.size()-1):
		var row: Array = rows[r]
		var first := vertices
		vertices += count*2
		for j in 2:
			var data: Array = rows[r+j]
			var name: String = data[4]
			if court and name.ends_with("Foot"):
				name = "Foot.L" if name=="LeftFoot" else "Foot.R"
			var b := sk.find_bone(name)
			var other := sk.find_bone(data[6]) if data.size()>6 else b
			var print_zone: bool = court and name in ["Chest","UpperChest","Spine"] and row[5] == GOLD
			var w: float = data[7] if data.size()>6 else 0.
			for i in count:
				var a := TAU*i/count
				var p := Vector3(x+cos(a)*data[1],data[0],data[3]+sin(a)*data[2])
				if side:
					p = Vector3(data[0]*side,1.5+cos(a)*data[1],p.z)
				st.set_uv(Vector2(p.x,p.y) if print_zone else Vector2.ZERO)
				st.set_color(row[5])
				st.set_bones(PackedInt32Array([b,other,0,0]))
				st.set_weights(PackedFloat32Array([1.-w,w,0,0]))
				p = _tailor(p, data[4])
				st.add_vertex(_fit(p,data[4]) if court else p)
		for i in count:
			var l := first+i
			var h := first+(i+1)%count
			for k in ([l,h,l+count,h,h+count,l+count] if side==1 else [l,l+count,h,h,l+count,h+count]):
				st.add_index(k)

# Shape the garment around its own axis. Keep joint centres and contact
# surfaces (hands, shoes) fixed on both rigs.
func _tailor(p: Vector3, bone: String) -> Vector3:
	if bone in ["Head", "Neck"]:
		p.y -= 0.084 if court else 0.026
		p.z -= 0.046 if court else 0.009
		p.x *= 0.92
	elif physique == "Muscular":
		# Original body section dimensions, with the corrected head, feet and bind.
		return p
	elif bone.ends_with("Arm"):
		p.y = 1.5 + (p.y - 1.5) * 0.83
		p.z = -0.04 + (p.z + 0.04) * 0.81
	elif bone.ends_with("Leg"):
		var axis := 0.114 * signf(p.x)
		p.x = axis + (p.x - axis) * 0.89
		p.z = -0.04 + (p.z + 0.04) * 0.82
	elif bone in ["Hips", "Spine", "Chest", "UpperChest"]:
		p.x *= lerpf(0.84, 0.97, smoothstep(1.15, 1.5, p.y))
		p.z = -0.04 + (p.z + 0.04) * 0.77
	return p

func _detail(p: Vector3, size: Vector3, color: Color, bone := "Head", n := 10) -> void:
	var rings := []
	for i in 7:
		var a := PI*i/6.0
		rings.append([p.y-cos(a)*size.y,sin(a)*size.x,sin(a)*size.z,p.z,bone,color])
	_cut(rings,p.x,0,n)

func _body() -> void:
	var h := "Hips"
	var c := "UpperChest"
	_cut([[.865,.15,.105,-.04,h,NAVY],[.945,.193,.14,-.04,h,NAVY],
		[1.04,.167,.123,-.045,h,NAVY],[1.06,.17,.119,-.046,h,NAVY]])
	_cut([[.976,.189,.145,-.04,h,NAVY],[.994,.19,.146,-.04,h,WHITE],
		[1.003,.192,.148,-.04,h,NAVY],[1.024,.194,.148,-.04,h,GOLD],
		[1.07,.2,.153,-.045,"Spine",GOLD,h,.45],[1.16,.184,.135,-.048,"Chest",GOLD,"Spine",.45],
		[1.31,.219,.147,-.047,c,GOLD,"Chest",.35],[1.415,.246,.162,-.032,c,GOLD],
		[1.49,.247,.134,-.04,c,GOLD],[1.535,.165,.112,-.062,c,NAVY],
		[1.559,.106,.097,-.075,c,WHITE],[1.56,.069,.075,-.075,c,SKIN]])
	_cut([[1.46,.072,.07,-.08,c,SKIN],[1.565,.072,.079,-.094,"Neck",SKIN],
		[1.674,.075,.08,-.093,"Head",SKIN]])
	if court:
		return
	# Folded hood and contrasting lining.
	_detail(Vector3(0,1.45,-.18),Vector3(.166,.129,.073),NAVY,c)
	_detail(Vector3(0,1.53,-.178),Vector3(.175,.049,.081),WHITE,c)
	for s in [-1,1]:
		_detail(Vector3(.058*s,1.449,.125),Vector3(.007,.092,.008),WHITE,c)
		_detail(Vector3(.058*s,1.362,.126),Vector3(.009,.016,.009),NAVY,c)

func _leg(s: int) -> void:
	var prefix := "Left" if s>0 else "Right"
	var t := prefix+"UpperLeg"
	var k := prefix+"LowerLeg"
	var f := prefix+"Foot"
	var x := .114*s
	# The lower sock ring shares the shoe control, so even a lifted
	# heel or planted toe cannot expose a gap beneath the shin.
	_cut([[.086,.039,.046,-.09,f,WHITE],[.134,.044,.051,-.09,f,WHITE],
		[.185,.045,.054,-.083,k,WHITE],[.218,.049,.062,-.082,k,NAVY],
		[.234,.05,.064,-.081,k,WHITE],[.249,.051,.065,-.08,k,GOLD],
		[.264,.053,.069,-.08,k,SKIN],[.378,.073,.091,-.079,k,SKIN],
		[.45,.066,.078,-.061,k,SKIN],[.54,.06,.077,-.038,k,SKIN,t,.49],
		[.62,.078,.085,-.04,t,SKIN],[.77,.093,.108,-.04,t,SKIN]],x)
	_cut([[.627,.08,.098,-.04,t,GOLD],[.634,.115,.136,-.04,t,GOLD],
		[.65,.115,.137,-.04,t,NAVY],[.661,.115,.137,-.04,t,WHITE],
		[.671,.115,.137,-.04,t,NAVY],[.81,.119,.15,-.04,t,NAVY],
		[.926,.112,.153,-.04,t,NAVY,"Hips",.45],[.99,.086,.132,-.04,"Hips",NAVY,t,.18]],x)
	_cut([[.003,.001,.001,-.02,f,RUBBER],[.006,.061,.159,-.02,f,WHITE],
		[.035,.064,.164,-.018,f,GOLD],[.048,.063,.16,-.018,f,NAVY],
		[.081,.061,.156,-.02,f,WHITE],[.098,.057,.122,-.05,f,WHITE],
		[.132,.056,.084,-.09,f,GOLD],[.147,.058,.079,-.09,f,NAVY],
		[.151,.04,.061,-.09,f,NAVY]],x)
	for i in 3:
		_detail(Vector3(x,.099+i*.009,.058-i*.018),Vector3(.035,.006,.009),NAVY,f,8)

func _arm(s: int) -> void:
	var prefix := "Left" if s>0 else "Right"
	var a := prefix+"UpperArm"
	var b := prefix+"LowerArm"
	var h := prefix+"Hand"
	_cut([[.155,.06,.078,-.04,"UpperChest",NAVY],[.234,.091,.107,-.04,a,NAVY,"UpperChest",.47],
		[.295,.092,.095,-.04,a,NAVY],[.36,.08,.081,-.04,a,GOLD],
		[.375,.081,.082,-.04,a,WHITE],[.39,.08,.081,-.04,a,NAVY],
		[.41,.078,.08,-.04,a,NAVY],[.413,.06,.066,-.04,a,SKIN],
		[.49,.047,.052,-.04,a,SKIN,b,.47],[.555,.056,.059,-.036,b,SKIN],
		[.67,.04,.041,-.03,b,WHITE if s==1 else SKIN],
		[.717,.034,.037,-.026,b,SKIN],[.747,.029,.035,-.025,h,SKIN],
		[.806,.033,.05,-.01,h,SKIN],[.865,.025,.046,.002,h,SKIN],
		[.897,.006,.029,.013,h,SKIN],[.898,0,0,.014,h,SKIN]],0,s)
	_detail(Vector3(.805*s,1.478,.043),Vector3(.046,.024,.02),SKIN,h)

func _head() -> void:
	var h := "Head"
	_cut([[1.568,.012,.015,.002,h,SKIN],[1.579,.055,.064,-.022,h,SKIN],
		[1.625,.086,.1,-.051,h,SKIN],[1.683,.101,.117,-.062,h,SKIN],
		[1.747,.101,.12,-.07,h,SKIN],[1.783,.096,.11,-.072,h,HAIR],
		[1.838,.074,.08,-.07,h,HAIR],[1.849,.01,.01,-.07,h,HAIR]])
	_detail(Vector3(0,1.729,-.115),Vector3(.108,.115,.095),HAIR)
	_detail(Vector3(0,1.663,.054),Vector3(.017,.029,.014),Color("a96041"))
	_detail(Vector3(0,1.622,.049),Vector3(.028,.003,.005),Color("52242a"))
	for s in [-1,1]:
		_detail(Vector3(.1*s,1.672,-.055),Vector3(.016,.034,.021),SKIN)
		_detail(Vector3(.111*s,1.652,-.04),Vector3(.008,.008,.008),WHITE)
		_detail(Vector3(.041*s,1.69,.046),Vector3(.016,.005,.006),Color("c8a68d"))
		_detail(Vector3(.04*s,1.69,.053),Vector3(.007,.006,.004),HAIR)
		_detail(Vector3(.043*s,1.704,.047),Vector3(.025,.005,.008),HAIR)
	_cut([[1.728,.11,.135,-.077,h,WHITE],[1.758,.113,.135,-.077,h,WHITE]])
	for j in 3:
		for i in 12:
			var a := TAU*(i+j*.4)/12.
			var r := .082-j*.025
			_detail(Vector3(cos(a)*r,1.794+j*.023+.006*sin(3*a),-.078+1.29*r*sin(a)),
				Vector3(.032,.032,.032),HAIR.lightened(.025*(i%3)),h,7)

## Reuse the game skeleton so the ball, contest and contact code see exactly
## the same joint transforms. Only the bind vertices and weights differ.
func dress_for_game(skeleton: Skeleton3D, build_type: String = "Athletic") -> void:
	physique = build_type
	sk = skeleton
	court = true
	var body := CharacterAppearance.find_mesh(skeleton.get_parent())
	if body:
		for i in body.get_surface_override_material_count():
			body.set_surface_override_material(i,null)
		body.get_parent().remove_child(body)
		body.queue_free()
	_skin()

func _skin() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body()
	for side in [-1,1]:
		_leg(side)
		_arm(side)
	_head()
	st.generate_normals()
	var surface := MeshInstance3D.new()
	surface.name = "Eleven"
	surface.mesh = st.commit()
	surface.skin = sk.create_skin_from_rest_transforms()
	surface.skeleton = NodePath("..")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .86
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if court:
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://scripts/world3d/eleven.gdshader")
		surface.material_override = fabric
	else:
		surface.material_override = mat
	sk.add_child(surface)

# Map the pattern to the court rig's measured T pose. Its footwear uses
# independent controls whose rest origins sit just above the outsole.
func _fit(p: Vector3, bone: String) -> Vector3:
	var scale := sk.global_transform.basis.get_scale().x
	if bone.ends_with("Foot"):
		var s := 1.0 if bone == "LeftFoot" else -1.0
		var origin := sk.get_bone_global_rest(sk.find_bone("Foot.L" if s>0 else "Foot.R")).origin
		return origin + (p-Vector3(.114*s,.018,-.057))/(scale*1.14)
	if bone.contains("Arm") or bone.ends_with("Hand"):
		var across := smoothstep(.43,.74,absf(p.x))
		p.x = signf(p.x)*maxf(0.,absf(p.x)-.047+.036*across)
		p.y -= .15-.03*across
		p.z += .18 + .023 * across
	elif bone.ends_with("Leg"):
		p.x *= .92
		p.y = .467+(p.y-.543)*(.66 if p.y>.543 else .97) + .078*smoothstep(.81,.99,p.y)
		p.z += .17 + .041 * (1.0 - smoothstep(.18,.54,p.y))
	elif bone in ["Neck","Head"]:
		p.y -= .055
		p.z += .234
	else:
		p.x *= .89
		p.y = .826+(p.y-.97)*1.01
		p.z += .164
	return p/scale
