extends Node
## Stand-in for the native NetHackGame node in the headless tests: reports a
## running game and records the input Session forwards to it.

var keys: Array = []
var clicks: Array = []
var texts: Array = []
var menus: Array = []
var extcmds: Array = []


func is_running() -> bool:
	return true


func has_started() -> bool:
	return true


func send_key(key: int) -> void:
	keys.append(key)


func send_click(x: int, y: int, mod: int) -> void:
	clicks.append([x, y, mod])


func send_text(text: String, cancelled: bool) -> void:
	texts.append([text, cancelled])


func send_menu(sel: PackedInt32Array, _counts: PackedInt64Array, cancelled: bool) -> void:
	menus.append([Array(sel), cancelled])


func send_extcmd(index: int) -> void:
	extcmds.append(index)


func clear() -> void:
	keys.clear()
	clicks.clear()
	texts.clear()
	menus.clear()
	extcmds.clear()


func shutdown(_ms: int) -> void:
	pass
