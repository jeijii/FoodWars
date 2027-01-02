extends SceneTree
## Turns the downloaded characters into customers: godot --headless --path . -s res://tools/make_assets/make_people.gd
## Then import again (godot --headless --path . --import). Only needed when the list below changes.
## It complains that it cannot find the pictures that the models point to. That is fine, they are read separately.
##
## Each one is stood up straight with arms and legs hanging down, turned to face -Z, and cut down to the
## 13 bones that Person moves. The mesh goes to assets/people and the picture to assets/textures/body_*.webp.

const FROM := "res://online_resources/Characters_psx_1.2/Characters_psx_02"
const MEN: Array[String] = ["Character_02", "Character_04", "Character_05", "Character_06", "Character_13", "Character_14", "Character_30", "Character_Male_33",
	"Character_Male_35", "Character_Male_36", "Character_Male_42", "Character_Male_45", "Character_Male_47", "Character_Male_48", "Character_Male_49", "Character_Male_52", "Character_Male_56"]
const WOMEN: Array[String] = ["Character_29_Female", "Character_31_Female", "Character_32_Female", "Character_33_Female", "Character_34_Female", "Character_35_Female", "Character_37_Female", "Character_38_Female",
	"Character_45_Female", "Character_48_Female", "Character_49_Female", "Character_51_Female", "Character_52_Female", "Character_54_Female", "Character_55_Female", "Character_Female_12",
	"Character_56_Female_Exotic_dancer", "Character_56_Female_Exotic_dancer_01", "Character_57_Female"]
## Where each of our bones starts and where the next one does, which must end up straight below it. Same order as Person.BONES.
const BONES: Array[Array] = [["Hips", ""], ["Spine1", ""], ["Neck", ""], ["LeftArm", "LeftForeArm"], ["LeftForeArm", "LeftHand"], ["RightArm", "RightForeArm"], ["RightForeArm", "RightHand"],
	["LeftUpLeg", "LeftLeg"], ["LeftLeg", "LeftFoot"], ["LeftFoot", ""], ["RightUpLeg", "RightLeg"], ["RightLeg", "RightFoot"], ["RightFoot", ""]]
const PARENTS: Array[int] = [-1, 0, 1, 1, 3, 1, 5, -1, 7, 8, -1, 10, 11]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/people"))
	for set: Array in [["Male", "man", MEN], ["Female", "woman", WOMEN]]:
		for i: int in set[2].size():
			_convert("%s/Models/Rig/%s/%s.fbx" % [FROM, set[0], set[2][i]], "%s/Textures/%s.png" % [FROM, set[2][i]], "%s_%02d" % [set[1], i + 1])
	quit()


## Fills everything that is not on the model with the colours next to it. Otherwise the background creeps in along
## the seams when the picture is shrunk for the distance, and people get lines on them that shimmer as they walk.
func _bleed(img: Image, uvs: PackedVector2Array, index: PackedInt32Array) -> void:
	var n := img.get_width()
	var used := PackedByteArray()
	used.resize(n * n)
	for t in range(0, index.size(), 3):
		var a := uvs[index[t]] * n
		var b := uvs[index[t + 1]] * n
		var c := uvs[index[t + 2]] * n
		var area := (b - a).cross(c - a)
		if absf(area) < 0.0001:
			continue
		var low := a.min(b).min(c).floor()
		var high := a.max(b).max(c).ceil()
		for y in range(maxi(int(low.y), 0), mini(int(high.y), n)):
			for x in range(maxi(int(low.x), 0), mini(int(high.x), n)):
				var p := Vector2(x + 0.5, y + 0.5)
				if (b - a).cross(p - a) / area >= 0.0 and (c - b).cross(p - b) / area >= 0.0 and (a - c).cross(p - c) / area >= 0.0:
					used[y * n + x] = 1
	# The outermost pixels on the model are often half background already, so leave those out where there is more inside.
	var data := img.get_data()
	var edge: Array[int] = []
	var known := used.duplicate()
	var beside := [1, -1, n, -n]
	for i in range(n, n * n - n):
		if used[i]:
			for step: int in beside:
				if not used[i + step]:
					for deeper: int in beside:
						if used[i + deeper] and used[i + deeper * 2 if i + deeper * 2 >= 0 and i + deeper * 2 < n * n else i]:
							known[i] = 0
					break
	# Outwards, one ring of pixels at a time, each the average of its known neighbours.
	for i in n * n:
		if not known[i]:
			for step: int in beside:
				if i + step >= 0 and i + step < n * n and known[i + step]:
					edge.append(i)
					break
	while not edge.is_empty():
		var next: Array[int] = []
		for i in edge:
			var sum := Vector3i.ZERO
			var count := 0
			for step: int in beside:
				var j := i + step
				if j >= 0 and j < n * n and known[j] == 1:
					sum += Vector3i(data[j * 3], data[j * 3 + 1], data[j * 3 + 2])
					count += 1
			if count > 0:
				data[i * 3] = sum.x / count
				data[i * 3 + 1] = sum.y / count
				data[i * 3 + 2] = sum.z / count
		for i in edge:
			known[i] = 1
		for i in edge:
			for step: int in beside:
				var j := i + step
				if j >= 0 and j < n * n and known[j] == 0:
					known[j] = 2  # waiting
					next.append(j)
		edge = next
	img.set_data(n, n, false, Image.FORMAT_RGB8, data)


func _convert(model: String, picture: String, name: String) -> void:
	var state := FBXState.new()
	var doc := FBXDocument.new()
	if doc.append_from_file(ProjectSettings.globalize_path(model), state) != OK:
		push_error("Cannot read " + model)
		return
	var scene := doc.generate_scene(state)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var shape: Node = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var skin: Skin = shape.skin
	var old: Array = shape.mesh.surface_get_arrays(0)
	var turn := Basis(Vector3.UP, PI)

	# Which of our bones each of theirs belongs to: its own, or that of the nearest parent we have.
	var ours: Array[int] = []
	for b in skeleton.get_bone_count():
		var at := b
		var found := -1
		while at >= 0 and found < 0:
			var called := skeleton.get_bone_name(at).get_slice("_", 1) if "_" in skeleton.get_bone_name(at) else skeleton.get_bone_name(at).get_slice(":", 1)
			called = {"Spine": "Spine1", "Head": "Neck"}.get(called, called)
			found = BONES.find_custom(func(o: Array) -> bool: return o[0] == called)
			at = skeleton.get_bone_parent(at)
		ours.append(maxi(found, 0))
	var place := func(called: String) -> Vector3:
		for b in skeleton.get_bone_count():
			if skeleton.get_bone_name(b).ends_with(called):
				return turn * skeleton.get_bone_global_rest(b).origin
		push_error("%s has no %s" % [name, called])
		return Vector3.ZERO

	# Straighten the limbs, joint by joint.
	var was: Array[Vector3] = []
	var joints := PackedVector3Array()
	var turns: Array[Basis] = []
	for i in BONES.size():
		was.append(place.call(BONES[i][0]))
		var straight := Basis.IDENTITY
		if BONES[i][1]:
			var side := 0.07 * signf(was[i].x) if i < 7 else 0.0  # arms clear of the hips
			straight = Basis(Quaternion((place.call(BONES[i][1]) - was[i]).normalized(), Vector3(side, -1, 0).normalized()))
		turns.append(straight)
		var parent := PARENTS[i]
		joints.append(was[i] if parent < 0 else joints[parent] + turns[parent] * (was[i] - was[parent]))

	var many: int = old[Mesh.ARRAY_BONES].size() / old[Mesh.ARRAY_VERTEX].size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var low := INF
	for v: int in old[Mesh.ARRAY_VERTEX].size():
		var point := Vector3.ZERO
		var normal := Vector3.ZERO
		var share := {}
		var total := 0.0
		for k in many:
			var w: float = old[Mesh.ARRAY_WEIGHTS][v * many + k]
			if w <= 0.0:
				continue
			var bind: int = old[Mesh.ARRAY_BONES][v * many + k]
			var b := skin.get_bind_bone(bind)
			if b < 0:
				b = skeleton.find_bone(skin.get_bind_name(bind))
			var o := ours[b]
			var stood := Transform3D(turn, Vector3.ZERO) * skeleton.get_bone_global_rest(b) * skin.get_bind_pose(bind)
			var p: Vector3 = stood * old[Mesh.ARRAY_VERTEX][v]
			point += (joints[o] + turns[o] * (p - was[o])) * w
			normal += turns[o] * (stood.basis * old[Mesh.ARRAY_NORMAL][v]).normalized() * w
			share[o] = share.get(o, 0.0) + w
			total += w
		points.append(point / total)
		normals.append(normal.normalized())
		low = minf(low, point.y / total)
		var order := share.keys()
		order.sort_custom(func(a: int, b: int) -> bool: return share[a] > share[b])
		order.resize(mini(order.size(), 4))
		var kept := 0.0
		for o: int in order:
			kept += share[o]
		for k in 4:
			bones.append(order[k] if k < order.size() else 0)
			weights.append(share[order[k]] / kept if k < order.size() else 0.0)
	for v in points.size():  # soles on the ground
		points[v].y -= low
	for i in joints.size():
		joints[i].y -= low

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = old[Mesh.ARRAY_TEX_UV]
	arrays[Mesh.ARRAY_INDEX] = old[Mesh.ARRAY_INDEX]
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("joints", joints)
	ResourceSaver.save(mesh, "res://assets/people/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	var img := Image.load_from_file(ProjectSettings.globalize_path(picture))
	var see_through := img.detect_alpha()
	img.convert(Image.FORMAT_RGB8)
	_bleed(img, old[Mesh.ARRAY_TEX_UV], old[Mesh.ARRAY_INDEX])
	img.save_webp("res://assets/textures/body_%s.webp" % name, true, 0.9)
	print("%s: %d triangles, %.2f m tall%s" % [name, old[Mesh.ARRAY_INDEX].size() / 3, mesh.get_aabb().size.y, ", see-through picture" if see_through else ""])
	scene.free()
