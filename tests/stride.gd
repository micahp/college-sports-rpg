extends Node
## Identical inputs and side camera on the day-one quad.
func _ready() -> void:
	GameState.reset()
	GameState.look_id = "look_a"
	Game.arrival = "start"
	var world := preload("res://scenes/world3d/campus3d.tscn").instantiate()
	add_child(world)
	world.ui.hide()
	var p = world.player
	var sk: Skeleton3D = p.model().find_children("*","Skeleton3D",true,false)[0]
	var foot := sk.find_bone("LeftFoot")
	if foot < 0:
		foot = sk.find_bone("Foot.L")
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 37.0
	var prev := Vector3.ZERO
	var ok := foot >= 0
	var samples: Array[float] = []
	for f in 260:
		await get_tree().physics_frame
		match f:
			12: Input.action_press("move_up")
			112: Input.action_press("sprint")
			212:
				Input.action_release("move_up")
				Input.action_release("sprint")
		var aim: Vector3 = p.global_position + Vector3.UP*.98
		cam.global_position = aim + Vector3(3.65,.1,-.72)
		cam.look_at(aim)
		if foot >= 0:
			var pos := sk.global_transform * sk.get_bone_global_pose(foot).origin
			if f in [40,140,248]:
				print("speed ", f," ",p.velocity.length())
				var speed: float = p.velocity.length()
				if f == 40: ok = ok and speed>1.0 and speed<2.0
				if f == 140: ok = ok and speed>4.0
				if f == 248: ok = ok and speed<.05
			if (f>38 and f<110 or f>140 and f<210) and pos.y<.145:
				samples.append(absf(pos.z-prev.z)*60.)
			prev = pos
		if f in [110,210]:
			if samples.size() < 8:
				ok = false
				samples.clear()
				continue
			samples.sort()
			ok = ok and samples[samples.size()/2] < .6
			print("stance speed ",f," n ",samples.size()," median ",samples[samples.size()/2])
			samples.clear()
	print("stride acceptance ",ok)
	get_tree().quit(0 if ok else 1)
