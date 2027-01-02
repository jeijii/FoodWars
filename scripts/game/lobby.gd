class_name Lobby
extends Node
## The waiting room before a match: who sits where, as whom, and whether they are ready.
## The host owns the list. Guests ask for changes and get the whole list back.

signal changed

var open := false
var running := false  # the match has already started: pick somebody, then drop in
var seats: Array = []  # by slot: [peer id, character, name, ready]; id 0 is a free seat
var bot_count := 3
var level := 1
var game: Node


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_left)


func hosting() -> bool:
	return multiplayer.is_server()


func solo() -> bool:
	return multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func my_id() -> int:
	return multiplayer.get_unique_id()


func my_seat() -> int:
	for i in seats.size():
		if seats[i][0] == my_id():
			return i
	return -1


## Which human has this character? -1 for nobody.
func holder(who: int) -> int:
	for i in seats.size():
		if seats[i][0] != 0 and seats[i][1] == who:
			return i
	return -1


func humans() -> int:
	return seats.filter(func(s: Array) -> bool: return s[0] != 0).size()


func everyone_ready() -> bool:
	return seats.all(func(s: Array) -> bool: return s[0] == 0 or s[3])


# --- Host ----------------------------------------------------------------

func open_room(who: int, called: String) -> void:
	open = true
	running = false
	seats = [[1, who, called, true]]
	while seats.size() < Rules.MAX_PLAYERS:
		seats.append([0, 0, "", false])
	changed.emit()


## After a match: same people, same characters, but nobody is ready yet.
func reopen(list: Array) -> void:
	open = true
	running = false
	seats = list
	_sync()


func set_rules(bots: int, difficulty: int) -> void:
	bot_count = clampi(bots, 0, Rules.MAX_PLAYERS - 1)
	level = clampi(difficulty, 0, Rules.BOT_LEVELS.size() - 1)
	_sync()


func launch() -> void:
	if not open or not hosting():
		return
	open = false
	game.begin_match(seats, maxi(bot_count, 1) if solo() else bot_count, level)


func _sync() -> void:
	changed.emit()
	if hosting() and open and not solo():
		for s: Array in seats:
			if s[0] > 1:
				_state.rpc_id(s[0], seats, bot_count, level, false)


func _on_left(id: int) -> void:
	if not hosting() or not open:
		return
	for i in seats.size():
		if seats[i][0] == id:
			seats[i] = [0, 0, "", false]
			_sync()


func _free_character(wanted: int) -> int:
	if holder(wanted) < 0:
		return wanted
	for who in 4:
		if holder(who) < 0:
			return who
	return wanted


@rpc("any_peer", "reliable")
func _knock(called: String, who: int) -> void:
	if not hosting():
		return
	var id := multiplayer.get_remote_sender_id()
	if game.playing:
		if game.peers.size() >= Rules.MAX_PLAYERS:
			_refused.rpc_id(id, Text.of("lobby.full_match"))
		else:
			_state.rpc_id(id, game.human_seats(), bot_count, level, true)
		return
	if not open or seats.any(func(s: Array) -> bool: return s[0] == id):
		return
	for i in seats.size():
		if seats[i][0] == 0:
			seats[i] = [id, _free_character(clampi(who, 0, 3)), game.tidy(called), false]
			_sync()
			return
	_refused.rpc_id(id, Text.of("lobby.full_lobby"))


@rpc("any_peer", "reliable")
func _ask(who: int, ready_now: bool) -> void:
	if hosting() and open:
		_change(multiplayer.get_remote_sender_id(), who, ready_now)


func _change(id: int, who: int, ready_now: bool) -> void:
	for i in seats.size():
		if seats[i][0] != id:
			continue
		var other := holder(who)
		if who >= 0 and who < 4 and (other < 0 or other == i):
			seats[i][1] = who
		seats[i][3] = ready_now or id == 1
	_sync()  # also when refused, so that the guest's screen is put right


# --- Everybody -----------------------------------------------------------

func enter(called: String, who: int) -> void:
	_knock.rpc_id(1, called, who)


func pick(who: int) -> void:
	if holder(who) >= 0 and holder(who) != my_seat():
		return
	if running:
		changed.emit()
	elif hosting():
		_change(1, who, true)
	else:
		_ask.rpc_id(1, who, false)


func set_ready(value: bool) -> void:
	if my_seat() >= 0 and not hosting():
		_ask.rpc_id(1, seats[my_seat()][1], value)


@rpc("authority", "reliable")
func _state(list: Array, bots: int, difficulty: int, already: bool) -> void:
	open = true
	running = already
	seats = list
	bot_count = bots
	level = difficulty
	if game.playing:
		game.leave_match()
	changed.emit()


@rpc("authority", "reliable")
func _refused(why: String) -> void:
	game.back_to_menu(why)
