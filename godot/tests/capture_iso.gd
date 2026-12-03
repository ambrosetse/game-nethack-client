extends SceneTree
## Not a test: draws a scripted level in the game scene with the isometric
## view and saves screenshots, for reviewing the view without the native core.
## Needs a display (not --headless):
##
##   godot --path godot --script res://tests/capture_iso.gd -- OUT_DIR [SET]
##
## SET is an isometric tileset (Settings.ISO_TILESETS; default gothic).
## Writes OUT_DIR/iso_<SET>_default.png (default zoom),
## OUT_DIR/iso_<SET>_zoomed.png and OUT_DIR/iso_<SET>_level.png (zoomed out
## to the whole level), in a 1280x720 window.

const FakeGame = preload("res://tests/fake_game.gd")
const GAME_ROOT := "res://scripts/game/game_root.gd"
const MAP_W := 80


func _initialize() -> void:
	_run()


func _glyph(names: Array, name: String, nth := 0) -> int:
	var found := -1
	for i in names.size():
		if names[i] == name:
			if nth == 0:
				return i
			nth -= 1
			found = i
	return found


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	var tiles := args[1] if args.size() > 1 else "gothic"
	var data = JSON.parse_string(FileAccess.get_file_as_string(
			"res://assets/tiles/glyph_map_isometric.json"))
	var names: Array = data.names
	var session: Node = root.get_node("Session")
	var settings: Node = root.get_node("Settings")
	settings.path = "user://capture_settings.cfg"
	settings.renderer = "isometric"
	settings.iso_tileset = tiles
	settings.language = "en"
	settings.apply_language()
	var fake := FakeGame.new()
	session.game = fake
	var model = session.model
	model.reset()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var gr: Node = (load(GAME_ROOT) as GDScript).new()
	root.add_child(gr)
	await process_frame
	gr._error.visible = false
	# the core's glyph table, when the extension is there, tells creatures
	# from terrain
	if ClassDB.class_exists("NetHackGame"):
		var core: Object = ClassDB.instantiate("NetHackGame")
		gr.view_iso.set_glyph_table(core.call("get_glyph_table"))
		core.free()

	var floor_g := _glyph(names, "floor of a room")
	var dark := _glyph(names, "dark part of a room")
	var corr := _glyph(names, "corridor")
	var wall0 := names.find("wall")  # S_vwall; then hwall, tl, tr, bl, br corners
	var vw := wall0
	var hw := wall0 + 1
	var tl := wall0 + 2
	var tr := wall0 + 3
	var bl := wall0 + 4
	var br := wall0 + 5
	var lit := {}
	var set_cell := func(x: int, y: int, g: int, seen: bool) -> void:
		model.set_glyph(x, y, g, 7, g)
		if seen:
			lit[y * MAP_W + x] = true
	# room 1, lit: walls x 6..22, y 2..12
	for y in range(2, 13):
		for x in range(6, 23):
			var g := floor_g
			if y == 2 or y == 12:
				g = hw
			elif x == 6 or x == 22:
				g = vw
			if x == 6 and y == 2: g = tl
			if x == 22 and y == 2: g = tr
			if x == 6 and y == 12: g = bl
			if x == 22 and y == 12: g = br
			set_cell.call(x, y, g, true)
	set_cell.call(22, 7, _glyph(names, "open door", 0), true)
	set_cell.call(14, 12, _glyph(names, "doorway"), true)
	set_cell.call(10, 5, _glyph(names, "fountain"), true)
	set_cell.call(19, 10, _glyph(names, "staircase down"), true)
	set_cell.call(16, 7, _glyph(names, "altar 0"), true)
	set_cell.call(8, 10, _glyph(names, "staircase up"), true)
	set_cell.call(6, 8, _glyph(names, "closed door", 0), true)
	set_cell.call(12, 6, _glyph(names, "gnome lord"), true)
	set_cell.call(20, 9, _glyph(names, "giant ant"), true)
	set_cell.call(15, 10, 3748, true)
	set_cell.call(9, 7, 3460, true)
	set_cell.call(13, 8, _glyph(names, "valkyrie"), true)
	set_cell.call(14, 9, _glyph(names, "kitten", 1), true)  # the tame one
	set_cell.call(18, 5, _glyph(names, "jackal"), true)
	set_cell.call(9, 10, _glyph(names, "newt"), true)
	set_cell.call(16, 4, 3470, true)
	set_cell.call(11, 9, 3610, true)
	set_cell.call(20, 6, 3800, true)
	# corridors, remembered
	for x in range(23, 34):
		set_cell.call(x, 7, corr, false)
	for y in range(13, 17):
		set_cell.call(14, y, corr, false)
	# room 2, remembered and dark
	for y in range(4, 11):
		for x in range(34, 44):
			var g := dark
			if y == 4 or y == 10:
				g = hw
			elif x == 34 or x == 43:
				g = vw
			if x == 34 and y == 4: g = tl
			if x == 43 and y == 4: g = tr
			if x == 34 and y == 10: g = bl
			if x == 43 and y == 10: g = br
			set_cell.call(x, y, g, false)
	set_cell.call(34, 7, _glyph(names, "closed door", 0), false)
	var bits := ""
	for i in MAP_W * 21:
		bits += "1" if lit.has(i) else "0"
	model.set_vision(MAP_W, 21, 13, 8, bits)
	for m in ["Hello Agnar, welcome to NetHack!  You are a neutral female human Valkyrie.",
			"You see here a fountain.", "The kitten picks up a gnome lord corpse."]:
		model.add_message(m, 0)
	for i in 30:
		await process_frame
	var vp := root.get_viewport()
	vp.get_texture().get_image().save_png(out.path_join("iso_%s_default.png" % tiles))
	gr.view_iso.zoom_by(1.6)
	gr.view_iso.camera().reset_smoothing()
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png(out.path_join("iso_%s_zoomed.png" % tiles))
	gr.view_iso.zoom_by(0.01)
	gr.view_iso.camera().reset_smoothing()
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png(out.path_join("iso_%s_level.png" % tiles))
	print("saved to ", out)
	gr.queue_free()
	await process_frame
	fake.free()
	quit(0)
