extends SceneTree
## Not a test: starts a real game (needs the GDExtension and the staged data)
## and saves screenshots of the mouse controls, for reviewing them.  Needs a
## display (not --headless):
##
##   godot --path godot --script res://tests/capture_controls.gd -- OUT_DIR [LANG]
##
## Writes OUT_DIR/controls_<LANG>_<view>.png for the 2D, isometric and 3D
## views, then the All commands panel, the direction pad (kick) and an
## inventory item's menu in the isometric view.

const GAME_ROOT := "res://scripts/game/game_root.gd"
const NhConst = preload("res://scripts/core/nh_const.gd")

var _out := ""
var _lang := "en"


func _initialize() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(20)
	var path := _out.path_join("controls_%s_%s.png" % [_lang, name])
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


## Waits until the core is at its command prompt, closing text windows and
## answering questions with Esc on the way.
func _to_command_prompt(gr: Node, session: Node) -> bool:
	for i in 600:
		await process_frame
		if gr.dialogs.is_open():
			if gr.dialogs._kind == "text":
				gr.dialogs._close_text()
			else:
				gr.dialogs._answer_key(27)
			continue
		if session.key_prompt() == "command":
			return true
		if session.key_prompt() != "":
			session.send_key(27)
	return false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir()
	_lang = args[1] if args.size() > 1 else "en"
	var session: Node = root.get_node("Session")
	var settings: Node = root.get_node("Settings")
	# let the autoloads finish _ready (Settings loads its file there)
	await process_frame
	# the smallest common laptop window, where the map area is tightest
	root.size = Vector2i(1280, 720)
	await process_frame
	settings.path = "user://capture_controls.cfg"
	# a --script run does not load the project's translations by itself
	for p in ProjectSettings.get_setting("internationalization/locale/translations",
			PackedStringArray()):
		var tr_res := load(p) as Translation
		if tr_res:
			TranslationServer.add_translation(tr_res)
	settings.language = _lang
	settings.apply_language()
	settings.renderer = "isometric"
	session.next_config = {"name": "Agnar", "role": "valkyrie", "race": "human",
		"gender": "female", "align": "neutral", "seed": 42}
	var gr: Node = (load(GAME_ROOT) as GDScript).new()
	root.add_child(gr)
	if not await _to_command_prompt(gr, session):
		printerr("no command prompt reached")
		quit(1)
		return
	for r in ["2d", "isometric", "3d"]:
		settings.renderer = r
		gr._apply_renderer()
		await _shot(r)
	settings.renderer = "isometric"
	gr._apply_renderer()
	gr.controls.open_panel()
	await _shot("commands")
	gr.controls.close_panel()
	# kick asks for a direction
	gr.controls.run_command("kick")
	await _frames(30)
	await _shot("direction")
	if gr.dialogs.is_open():
		gr.dialogs._answer_key(27)
	await _to_command_prompt(gr, session)
	var hud = gr.hud
	for i in session.model.inventory.size():
		var it: Dictionary = session.model.inventory[i]
		if not it.header and it.letter != "":
			hud.open_item_menu(it, Vector2(root.get_visible_rect().size.x - 420, 120))
			break
	await _shot("item_menu")
	hud._item_menu.hide()
	gr.queue_free()
	await _frames(5)
	quit(0)
