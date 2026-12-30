extends Node
## Every sound the game asks for exists, takes change, people keep their own voice, and loops go round without a click.
## godot --headless --path . res://tests/sound_test.tscn

var _failed := 0
var _passed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", what)


func _ready() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var sfx: Sfx = game.sfx
	game.start_solo(0, 3, 1)
	await get_tree().physics_frame

	var asked := {}
	var said := RegEx.create_from_string("(?:sfx\\.(?:play|play_flat|loop|stream)|\\t(?:play|play_flat)|[^_]stream|_ambient)\\(([^\\n]*)")
	var word := RegEx.create_from_string("\"([a-z_]+)\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in said.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				for w in word.search_all(m.get_string(1)):
					asked[w.get_string(1)] = file
	for name: String in ["splat", "dig", "dump", "strain", "fart", "relief", "boing", "gun", "beep", "squirt", "groan", "place", "flip", "pickup", "scream", "powerup", "shake", "gurgle", "alert", "clang"]:
		asked[name] = "main.gd"  # through fx()
	for other: String in ["puke", "puked", "spill"]:
		asked.erase(other)
	var used := {}
	for name: String in asked:
		var voiced: bool = not sfx._takes.has(name)
		var there := true
		for v in Sfx.VOICES if voiced else [""]:
			var full := name + "_" + v if voiced else name
			there = there and sfx._takes.has(full)
			used[full] = true
		check(there, "%s, asked for in %s, exists" % [name, asked[name]])
	var spare := sfx._takes.keys().filter(func(k: String) -> bool: return not used.has(k))
	check(spare.is_empty(), "nothing is shipped that is never played: %s" % [spare])

	var twice := false
	for i in 200:
		twice = twice or sfx.stream("ouch_m1") == sfx.stream("ouch_m1")
	check(not twice, "the same take never comes twice in a row")

	for p: Player in game.players.slice(0, 4):
		check(game._speaker(p.position + Vector3.UP) == Person.CHAR_VOICES[p.who], "player %d speaks with their own voice" % p.slot)
	var pitches := {}
	for id in Person.LOOKS:
		var v := Person.voice(id)
		check(v[0] in Sfx.VOICES and v[0].begins_with("m") == (id < Person.MEN) and absf(v[1]) <= 2.0, "customer %d has a voice that suits them" % id)
		pitches[v] = true
	check(pitches.size() >= 20, "customers sound different from each other (%d voices)" % pitches.size())

	var before := sfx.get_child_count()
	sfx.play("ouch", game.players[1].position)
	var p := sfx.get_child(before) as AudioStreamPlayer3D
	check(p.stream in sfx._takes["ouch_" + Person.CHAR_VOICES[game.players[1].who][0]], "a player who is hit cries out in that voice")
	for i in 50:
		sfx.play("clang", Vector3.ZERO)
	var low := 9.0
	var high := 0.0
	for child in sfx.get_children():
		if child is AudioStreamPlayer3D and child.stream in sfx._takes.clang:
			low = minf(low, child.pitch_scale)
			high = maxf(high, child.pitch_scale)
	check(low >= Sfx.semitones(-1.0) and high <= Sfx.semitones(1.0) and high - low > 0.06, "the pitch drifts by up to a semitone (%.3f to %.3f)" % [low, high])

	for name: String in sfx._takes:
		if name.ends_with("_loop"):
			var s: AudioStreamWAV = sfx._takes[name][0]
			check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end > s.mix_rate * 4, name + " goes round")
	print("sound: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(_failed)
