extends Node
## Select the muscular build from the actual title control, round-trip
## the save state, and compare both campus skins on their shared rig.
func _ready() -> void:
	GameState.reset()
	var title := preload("res://scenes/app/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	var pickers := get_tree().get_nodes_in_group("physique_pickers")
	if pickers.size() != 2:
		push_error("Expected both physique pickers")
		get_tree().quit(1)
		return
	var picker: OptionButton = pickers[0]
	picker.select(1)
	picker.item_selected.emit(1)
	if (pickers[1] as OptionButton).selected != 1 or title._physique != "Muscular":
		push_error("Physique pickers out of sync")
		get_tree().quit(1)
		return
	GameState.physique = title._physique
	var data := GameState.to_save_dict()
	GameState.reset()
	GameState.from_save_dict(data)
	if GameState.physique != "Muscular":
		push_error("Physique not saved")
		get_tree().quit(1)
		return
	data.erase("physique")
	GameState.from_save_dict(data)
	if GameState.physique != "Athletic":
		push_error("Legacy career did not default to Athletic")
		get_tree().quit(1)
		return
	var mesh_script := preload("res://scripts/world3d/varsity.gd")
	var b := mesh_script.new()
	var lean: Node3D = b.build("Athletic")
	add_child(lean)
	var m := mesh_script.new()
	var bulk: Node3D = m.build("Muscular")
	add_child(bulk)
	var a: Skeleton3D = lean.find_children("*","Skeleton3D",true,false)[0]
	var c: Skeleton3D = bulk.find_children("*","Skeleton3D",true,false)[0]
	var av: PackedVector3Array = a.get_node("Eleven").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bv: PackedVector3Array = c.get_node("Eleven").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var changed := 0
	for i in av.size():
		if av[i].distance_to(bv[i]) > 0.001:
			changed += 1
	for i in a.get_bone_count():
		if a.get_bone_rest(i) != c.get_bone_rest(i):
			push_error("Physique changed the shared rest skeleton")
			get_tree().quit(1)
			return
	print("Physique selection, save and legacy save okay; ",changed,"/",av.size()," vertices differ; rest skeleton identical")
	get_tree().quit(0 if av.size() == bv.size() and changed > 200 else 1)
