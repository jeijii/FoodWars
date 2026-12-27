class_name Online
extends Node
## Steam: lobbies, join codes and invites, through the GodotSteam extension in addons/godotsteam.
## Steam is looked up at run time, so the game still opens (solo only) when it is missing.

signal hosted(peer: MultiplayerPeer)
signal joining(peer: MultiplayerPeer)
signal failed(why: String)
signal found(games: Array)  # [{lobby, code, players}]

const APP_ID := 480  # Valve's public test app. Swap in our own once we have one.
## App 480 is shared with everyone else who is testing, so our lobbies carry this key and searches ask for it.
const GAME_KEY := "foodwars-b61e7d94-2f0c-4a7b-9c53-e8a1d7f0364a"
const VERSION := "3"  # raise it when the network messages change, so mismatched builds cannot meet
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no I, O, 0 or 1
const LOBBY_PUBLIC := 2
const EQUAL := 0
const WORLDWIDE := 3
const OK_RESULT := 1

static var _started := false
static var wanted := true  # tests switch Steam off
static var pending_lobby := 0  # an invite accepted during another game

var ready_to_play := false
var why_not := "Steam is off"
var lobby := 0
var code := ""
var _steam: Object
var _hosting := false
var _searching := ""  # "code", "browse" or nothing
var _waiting := 0.0


func _ready() -> void:
	_start_steam()


func _start_steam() -> void:
	if not wanted or DisplayServer.get_name() == "headless":
		return
	if not Engine.has_singleton("Steam"):
		why_not = "The GodotSteam extension did not load"
		return
	_steam = Engine.get_singleton("Steam")
	if not _started:  # once per run; going back to the menu makes a new Online
		var result: Dictionary = _steam.steamInitEx(APP_ID, true)
		if result.status != 0:
			why_not = "Steam is not running or not signed in. Start it, sign in, then try again"
			push_warning("Steam: %s" % result.verbal)
			return
		_started = true
	ready_to_play = true
	_steam.initRelayNetworkAccess()
	_steam.lobby_created.connect(_on_lobby_created)
	_steam.lobby_joined.connect(_on_lobby_joined)
	_steam.lobby_match_list.connect(_on_lobby_list)
	_steam.join_requested.connect(func(id: int, _friend: int) -> void: invited(id))


## Lobby to join straight away: from an invite, or from Steam starting the game with one.
func first_lobby() -> int:
	var id := pending_lobby
	pending_lobby = 0
	var args := OS.get_cmdline_args()
	var at := args.find("+connect_lobby")
	if id == 0 and at >= 0 and at + 1 < args.size() and not Engine.has_meta("used_launch_lobby"):
		Engine.set_meta("used_launch_lobby", true)
		id = int(args[at + 1])
	return id


func my_name() -> String:
	return _steam.getPersonaName() if ready_to_play else ""


func _process(delta: float) -> void:
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0:
			leave()
			failed.emit("Steam did not answer in time. Try again")


func host() -> void:
	if not _check():
		return
	_hosting = true
	_waiting = 15.0
	_steam.createLobby(LOBBY_PUBLIC, Rules.MAX_PLAYERS)


func join_code(text: String) -> void:
	if not _check():
		return
	code = text.strip_edges().to_upper()
	if code.length() != 5:
		failed.emit("A join code has 5 letters")
		return
	_search("code")


func browse() -> void:
	if _check():
		_search("browse")


func join_lobby(id: int) -> void:
	if not _check():
		return
	_hosting = false
	_waiting = 20.0
	_steam.joinLobby(id)


func invited(id: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not get_parent().playing and not get_parent().lobby.open:
		join_lobby(id)
	else:
		pending_lobby = id
		get_parent().leave()


func invite_friends() -> void:
	if lobby != 0:
		_steam.activateGameOverlayInviteDialog(lobby)


func leave() -> void:
	_waiting = 0.0
	_searching = ""
	if lobby != 0:
		_steam.leaveLobby(lobby)
	lobby = 0


func _check() -> bool:
	if not ready_to_play:
		_start_steam()  # it may have been started since
	if not ready_to_play:
		failed.emit(why_not)
	return ready_to_play and _waiting <= 0.0


func _search(kind: String) -> void:
	_searching = kind
	_waiting = 15.0
	_steam.addRequestLobbyListStringFilter("game", GAME_KEY, EQUAL)
	_steam.addRequestLobbyListStringFilter("version", VERSION, EQUAL)
	if kind == "code":
		_steam.addRequestLobbyListStringFilter("code", code, EQUAL)
	_steam.addRequestLobbyListDistanceFilter(WORLDWIDE)
	_steam.requestLobbyList()


func _peer() -> MultiplayerPeer:
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	peer.set("server_relay", true)
	return peer


func _on_lobby_created(result: int, id: int) -> void:
	if _waiting <= 0.0 or not _hosting:  # given up on, or playing something else by now
		if result == OK_RESULT:
			_steam.leaveLobby(id)
		return
	_waiting = 0.0
	if result != OK_RESULT:
		_hosting = false
		failed.emit("Steam would not open a lobby (error %d)" % result)
		return
	lobby = id
	code = ""
	for i in 5:
		code += CODE_LETTERS[randi() % CODE_LETTERS.length()]
	_steam.setLobbyData(id, "game", GAME_KEY)
	_steam.setLobbyData(id, "version", VERSION)
	_steam.setLobbyData(id, "code", code)
	_steam.setLobbyJoinable(id, true)
	var peer := _peer()
	var error: int = peer.call("host_with_lobby", id)
	if error != OK:
		leave()
		failed.emit("Could not open the Steam connection (error %d)" % error)
		return
	hosted.emit(peer)


func _on_lobby_list(lobbies: Array) -> void:
	var kind := _searching
	_searching = ""
	_waiting = 0.0
	if kind == "code":
		if lobbies.is_empty():
			failed.emit("No game found with the code %s" % code)
		else:
			join_lobby(lobbies[0])
	elif kind == "browse":
		found.emit(lobbies.map(func(id: int) -> Dictionary: return {"lobby": id, "code": _steam.getLobbyData(id, "code"), "players": _steam.getNumLobbyMembers(id)}))


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _hosting or id == lobby:  # Steam also reports us entering our own lobby
		return
	if _waiting <= 0.0:
		_steam.leaveLobby(id)
		return
	_waiting = 0.0
	if response != OK_RESULT:
		failed.emit("Could not get into that game. It may be full or finished")
		return
	lobby = id
	if _steam.getLobbyData(id, "game") != GAME_KEY or _steam.getLobbyData(id, "version") != VERSION:
		leave()
		failed.emit("That game is running a different version of Food Wars")
		return
	code = _steam.getLobbyData(id, "code")
	var peer := _peer()
	var error: int = peer.call("connect_to_lobby", id)
	if error != OK:
		leave()
		failed.emit("Could not reach the host (error %d)" % error)
		return
	joining.emit(peer)
