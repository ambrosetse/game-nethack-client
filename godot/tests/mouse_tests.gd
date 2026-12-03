extends RefCounted
## Mouse-control checks for run_tests.gd (section 12): every on-screen control
## sends what the keyboard would.  `t` is the test runner (a SceneTree): its
## root, process_frame, _fail, _key_event and _read_po are used.

const NhConst = preload("res://scripts/core/nh_const.gd")
const Commands = preload("res://scripts/ui/commands.gd")
const DirectionPad = preload("res://scripts/ui/direction_pad.gd")
const CoreText = preload("res://scripts/core/core_text.gd")
const TEST_SETTINGS := "user://test_settings_mouse.cfg"

var t


func _init(runner) -> void:
	t = runner


## 12a. Labels and the engine's command table (the table needs the
## GDExtension, as in CI): every command the player can give is in the panel
## under a category of its own (none left in "Other"), every command the
## category table names exists in the engine, and each action-bar command is
## sent as the engine binds it (its default key, or '#' and its name for a
## Meta-key or unbound command).
func check_command_table() -> void:
	var labels: Dictionary = t._read_po("res://locale/en.po")
	var keys := []
	for a in Commands.ACTION_BAR:
		keys.append(a[1])
	for f in Commands.FRONTEND:
		keys.append_array([f[1], f[2]])
	keys.append_array(Commands.CATEGORY_ORDER)
	for cls in Commands.ITEM_ACTIONS:
		for a in Commands.ITEM_ACTIONS[cls]:
			keys.append(a[1])
	for a in Commands.ITEM_ALWAYS:
		keys.append(a[1])
	for g in DirectionPad.GRID:
		keys.append("DIR_" + String(g[0]).to_upper())
	keys.append_array(["DIR_UP", "DIR_DOWN", "CMD_PANEL_TITLE", "CMD_COUNT", "CMD_COUNT_HINT",
		"CMD_COUNT_CLEAR", "DIALOG_COUNT", "DIALOG_COUNT_OK", "DIALOG_PAGE_UP", "DIALOG_PAGE_DOWN",
		"DIALOG_SELECT_ALL", "DIALOG_SELECT_NONE", "PROMPT_GETPOS", "PROMPT_PICK",
		"PROMPT_DIRECTION", "PROMPT_KEY", "PROMPT_CONTINUE", "HUD_INVENTORY_HINT"])
	for k in keys:
		if not labels.has(k):
			t._fail("mouse-control label %s is not in the UI string table" % k)
	if not ClassDB.class_exists("NetHackGame"):
		print("command table: GDExtension not loaded, engine comparison skipped")
		return
	var session: Node = t.root.get_node("Session")
	var table: Array = session.command_list()
	if table.size() < 100:
		t._fail("engine command table has %d rows" % table.size())
		return
	var playable := 0
	var names := {}
	for cmd in table:
		names[cmd.name] = cmd
		if Commands.playable(cmd):
			playable += 1
	var entries := Commands.panel_entries(table)
	var listed := 0
	for cat in entries:
		listed += entries[cat].size()
	if listed != playable:
		t._fail("command panel lists %d commands, the engine has %d" % [listed, playable])
	for cmd in entries[Commands.CAT_OTHER]:
		t._fail("engine command #%s has no category in commands.gd" % cmd.name)
	# commands compiled only with some build options
	var optional := ["bugreport", "shell", "suspend"]
	for name in Commands.CATEGORY:
		if not names.has(name) and not name in optional:
			t._fail("commands.gd categorises #%s, which the engine does not have" % name)
	for a in Commands.ACTION_BAR:
		var id: String = a[0]
		if id.begins_with("@"):
			continue
		if not names.has(id):
			t._fail("action bar command %s is not in the engine's table" % id)
			continue
		var spec := Commands.action_spec(table, id)
		var key := int(names[id].key)
		if key > 0 and key < 128:
			if spec != {"key": key}:
				t._fail("action bar %s sends %s, the engine binds %d" % [id, spec, key])
			var fallback := Commands.action_spec([], id)
			if fallback != {"key": key}:
				t._fail("action bar %s default %s differs from the engine's key %d" % [id, fallback, key])
		elif spec != {"ext": int(names[id].index)}:
			t._fail("action bar %s sends %s, want #%s (row %d)" % [id, spec, id, names[id].index])
	# every panel description is translated in every language
	for cmd in table:
		var desc: String = cmd.get("desc", "")
		if not Commands.playable(cmd) or desc.is_empty():
			continue
		for lang in ["zh_TW", "zh_CN", "ko", "ja"]:
			if CoreText.translate(desc, lang) == desc:
				t._fail("panel description '%s' has no %s translation" % [desc, lang])
	print("command table: %d engine commands, %d in the panel" % [table.size(), listed])


## The keys and extended-command rows one press is expected to send.
static func _expect(spec: Dictionary, prefix: Array = []) -> Array:
	if spec.has("ext"):
		return [prefix + ["#".unicode_at(0)], [spec.ext]]
	return [prefix + [spec.key], []]


static func _command_prompt(session: Node) -> void:
	session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1, "b": NhConst.INPUT_COMMAND}


## The core's answer to '#': the extended-command request (auto-answered).
static func _post_extcmd(session: Node) -> void:
	session._on_request({"type": NhConst.EV_REQ_EXTCMD, "items": []})


static func _button_by_text(parent: Node, text: String) -> Button:
	for b in parent.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


## 12. Mouse controls in the game scene.
func check_scene(gr: Node, session: Node, settings: Node, fake) -> void:
	var c = gr.controls
	if c == null:
		t._fail("game scene has no action bar")
		return
	var table: Array = c.command_table()
	var model = session.model
	model.number_pad = false
	var n := 0
	for a in Commands.ACTION_BAR:
		var id: String = a[0]
		var b: Button = c.action_button(id)
		if b == null or not b.is_visible_in_tree():
			t._fail("action bar button %s missing or hidden" % id)
			continue
		if id.begins_with("@"):
			continue
		var spec := Commands.action_spec(table, id)
		if spec.is_empty():
			print("action bar %s: no engine table, not checked" % id)
			continue
		fake.clear()
		_command_prompt(session)
		b.pressed.emit()
		if spec.has("ext"):
			_post_extcmd(session)
		var want := _expect(spec)
		if fake.keys != want[0] or fake.extcmds != want[1]:
			t._fail("action bar %s sent keys %s ext %s, want %s %s"
					% [id, fake.keys, fake.extcmds, want[0], want[1]])
		n += 1
	await _check_bar_placement(gr, settings)
	# nothing is sent while the core is busy
	fake.clear()
	session.pending_request = {}
	c.action_button("search").pressed.emit()
	if not fake.keys.is_empty():
		t._fail("action bar sent %s with no key request pending" % [fake.keys])
	# commands wait for the command prompt: a position pick or a key wait has
	# its own buttons, and an item command there arms no item letter
	for b in [NhConst.INPUT_GETPOS, NhConst.INPUT_OTHER]:
		fake.clear()
		session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1, "b": b}
		c.action_button("search").pressed.emit()
		c.run_item_command("eat", "f")
		if not fake.keys.is_empty() or fake.extcmds.size() > 0 or session._auto_item != "":
			t._fail("commands fired outside the command prompt (b=%d): keys %s, item '%s'"
					% [b, fake.keys, session._auto_item])
	session.pending_request = {}
	# count prefix: 20 then search ("20s"; "n20s" with the number pad)
	for np in [false, true]:
		model.number_pad = np
		fake.clear()
		_command_prompt(session)
		c._count_spin.value = 20
		c.action_button("search").pressed.emit()
		var want: Array = (["n".unicode_at(0)] if np else []) \
				+ ["2".unicode_at(0), "0".unicode_at(0), "s".unicode_at(0)]
		if fake.keys != want:
			t._fail("count 20 + search sent %s, want %s (number_pad %s)" % [fake.keys, want, np])
		if c._count_spin.value != 0:
			t._fail("the count is not cleared after use")
	model.number_pad = false
	var panel_n := await _check_panel(gr, session, fake, table)
	await _check_frontend(gr, session, settings, fake)
	await check_direction_pad(gr, session, fake)
	await check_prompt_bar(gr, session, fake)
	await check_dialogs(gr, session, fake)
	await check_item_menu(gr, session, fake)
	session.pending_request = {}
	print("mouse controls: %d action bar buttons, %d panel commands" % [n, panel_n])


## The bar is visible and below the map's centre in every view, and the hero
## is shown in the middle of the map area the HUD leaves (game_root.map_rect),
## at the default window size and at 1280x720 where the window can resize.
func _check_bar_placement(gr: Node, settings: Node) -> void:
	var c = gr.controls
	var r0: String = settings.renderer
	var old_size: Vector2i = t.root.size
	for size in [old_size, Vector2i(1280, 720)]:
		t.root.size = size
		await t.process_frame
		await t.process_frame
		if t.root.size != size:
			print("bar placement: window cannot be resized here; %s skipped" % size)
			continue
		for r in ["2d", "isometric", "3d"]:
			settings.renderer = r
			gr._apply_renderer()
			await t.process_frame
			await t.process_frame
			var vp: Rect2 = c.get_viewport_rect()
			var bar: Rect2 = c._bar.get_global_rect()
			if not c._bar.is_visible_in_tree() or bar.size.y < 40:
				t._fail("action bar not shown in the %s view" % r)
			if bar.position.y < vp.size.y * 0.55 or bar.end.y > vp.size.y:
				t._fail("action bar spans %.0f-%.0f of %.0f px in %s: over the map's centre"
						% [bar.position.y, bar.end.y, vp.size.y, r])
			var area: Rect2 = gr.map_rect()
			var hero := _hero_on_screen(gr, r)
			if not area.has_point(hero) or hero.distance_to(area.get_center()) > 6.0:
				t._fail("%s view at %s shows the hero at %s, want the middle of %s"
						% [r, size, hero, area])
	t.root.size = old_size
	settings.renderer = r0
	gr._apply_renderer()
	await t.process_frame


## Where the hero's cell is drawn on screen in view `r` (camera pans snapped).
func _hero_on_screen(gr: Node, r: String) -> Vector2:
	var hero: Vector2i = gr.view_2d.model.hero
	match r:
		"2d":
			gr.view_2d._center(true)
			var local: Vector2 = (Vector2(hero) + Vector2(0.5, 0.5)) * gr.atlas.tile_size
			return gr.view_2d.get_global_transform_with_canvas() * local
		"isometric":
			gr.view_iso._center(true)
			var p: Vector2 = gr.view_iso.ground_point(Vector2(hero), gr.iso_atlas.iso)
			return gr.view_iso.get_global_transform_with_canvas() * p
	gr.view_3d._follow()
	return gr.view_3d._camera.unproject_position(gr.view_3d._cell_pos(hero.x, hero.y))


## The "All commands" panel: every entry of the engine's table the player can
## give sends its key, or '#' and its name; Esc closes the panel.
func _check_panel(gr: Node, session: Node, fake, table: Array) -> int:
	var c = gr.controls
	c.action_button("@commands").pressed.emit()
	if not c.panel_open():
		t._fail("All commands did not open the panel")
	if not gr._modal_open():
		t._fail("the open command panel does not block map input")
	var panel_n := 0
	for cmd in table:
		var b: Button = c.panel_button(cmd.name)
		if not Commands.playable(cmd):
			if b != null:
				t._fail("panel lists #%s, which the player cannot give" % cmd.name)
			continue
		if b == null:
			t._fail("panel has no button for #%s" % cmd.name)
			continue
		if b.text.strip_edges().is_empty():
			t._fail("panel button for #%s has no text" % cmd.name)
		c.open_panel()
		fake.clear()
		_command_prompt(session)
		b.pressed.emit()
		var spec := Commands.send_spec(cmd)
		if spec.has("ext"):
			_post_extcmd(session)
		var want := _expect(spec)
		if fake.keys != want[0] or fake.extcmds != want[1]:
			t._fail("panel #%s sent keys %s ext %s, want %s %s"
					% [cmd.name, fake.keys, fake.extcmds, want[0], want[1]])
		if c.panel_open():
			t._fail("panel stays open after #%s" % cmd.name)
		panel_n += 1
	c.open_panel()
	t.root.push_input(t._key_event(KEY_ESCAPE, 0))
	await t.process_frame
	if c.panel_open():
		t._fail("Esc does not close the command panel")
		c.close_panel()
	return panel_n


## The buttons beside the message log do what F1-F5 and Esc do.
func _check_frontend(gr: Node, session: Node, settings: Node, fake) -> void:
	var c = gr.controls
	for f in Commands.FRONTEND:
		if c.frontend_button(f[0]) == null:
			t._fail("no button for %s" % f[0])
			return
	fake.clear()
	_command_prompt(session)
	c.frontend_button("@help").pressed.emit()
	if fake.keys != ["?".unicode_at(0)]:
		t._fail("Help button sent %s, want [?]" % [fake.keys])
	var inv: bool = gr.hud._inventory_panel.visible
	c.frontend_button("@inventory").pressed.emit()
	if gr.hud._inventory_panel.visible == inv:
		t._fail("Items button did not toggle the inventory panel")
	gr.hud.toggle_inventory()
	var hist: bool = gr.hud.history_open()
	c.frontend_button("@history").pressed.emit()
	if gr.hud.history_open() == hist:
		t._fail("History button did not toggle the message history")
	gr.hud.toggle_history()
	var top: bool = gr.view_3d._top_down
	c.frontend_button("@camera").pressed.emit()
	if gr.view_3d._top_down == top:
		t._fail("Camera button did not change the 3D camera")
	gr.view_3d.toggle_camera()
	var saved_path: String = settings.path
	settings.path = TEST_SETTINGS
	var r0: String = settings.renderer
	c.frontend_button("@view").pressed.emit()
	if settings.renderer != settings.next_renderer(r0):
		t._fail("View button moved %s to %s" % [r0, settings.renderer])
	settings.renderer = r0
	gr._apply_renderer()
	settings.path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_command_prompt(session)
	c.frontend_button("@menu").pressed.emit()
	if not gr._pause.visible:
		t._fail("Menu button did not open the in-game menu")
	gr._pause.visible = false
	await t.process_frame


## getdir's question shows the direction pad; each button sends the movement
## key of the current scheme, '<' '>' '.' and Esc; keyboard arrows still work.
func check_direction_pad(gr: Node, session: Node, fake) -> void:
	var dlg = gr.dialogs
	var getdir := {"type": NhConst.EV_REQ_YN, "s": "In what direction?", "s2": "", "a": 0, "b": 1}
	for np in [false, true]:
		session.model.number_pad = np
		for g in DirectionPad.GRID + [["up"], ["down"]]:
			fake.clear()
			session._on_request(getdir)
			await t.process_frame
			if dlg._kind != "direction":
				t._fail("getdir opened a '%s' dialog, want the direction pad" % dlg._kind)
				return
			var b: Button = dlg.panel().find_child("Dir_" + g[0], true, false)
			if b == null:
				t._fail("direction pad has no %s button" % g[0])
				dlg._answer_key(27)
				continue
			b.pressed.emit()
			var want := DirectionPad.key_for(g[0], np)
			if fake.keys != [want]:
				t._fail("direction %s sent %s, want [%d] (number_pad %s)" % [g[0], fake.keys, want, np])
			if dlg.is_open():
				t._fail("direction pad stays open after %s" % g[0])
	session.model.number_pad = false
	var expect := {"nw": "y", "n": "k", "ne": "u", "w": "h", "self": ".", "e": "l",
		"sw": "b", "s": "j", "se": "n", "up": "<", "down": ">"}
	for id in expect:
		if DirectionPad.key_for(id, false) != String(expect[id]).unicode_at(0):
			t._fail("direction %s is key %d, want %s" % [id, DirectionPad.key_for(id, false), expect[id]])
	var expect_np := {"nw": "7", "n": "8", "ne": "9", "w": "4", "e": "6", "sw": "1", "s": "2", "se": "3"}
	for id in expect_np:
		if DirectionPad.key_for(id, true) != String(expect_np[id]).unicode_at(0):
			t._fail("number-pad direction %s is key %d, want %s" % [id, DirectionPad.key_for(id, true), expect_np[id]])
	# Cancel, and a keyboard arrow, answer it too
	for c in [["cancel", [27]], ["arrow", ["h".unicode_at(0)]]]:
		fake.clear()
		session._on_request(getdir)
		await t.process_frame
		if c[0] == "cancel":
			var b := _button_by_text(dlg.panel(), "UI_CANCEL")
			if b:
				b.pressed.emit()
		else:
			t.root.push_input(t._key_event(KEY_LEFT, 0))
			await t.process_frame
		if fake.keys != c[1]:
			t._fail("direction pad %s sent %s, want %s" % [c[0], fake.keys, c[1]])
		if dlg.is_open():
			dlg._answer_key(27)
	print("direction pad: vi-keys and number pad")


## The prompt bar: picking a position (Pick '.', Cancel Esc; a click picks the
## clicked cell; Esc cancels instead of opening the menu), a direction read as
## a key, and any other key (Continue / Cancel).
func check_prompt_bar(gr: Node, session: Node, fake) -> void:
	var c = gr.controls
	var cases := [
		# [b, a, kind, button text, keys]
		[NhConst.INPUT_GETPOS, 1, "getpos", "PROMPT_PICK", [".".unicode_at(0)]],
		[NhConst.INPUT_GETPOS, 1, "getpos", "UI_CANCEL", [27]],
		[NhConst.INPUT_OTHER, 0, "key", "PROMPT_CONTINUE", [32]],
		[NhConst.INPUT_OTHER, 0, "key", "UI_CANCEL", [27]],
		[NhConst.INPUT_GETDIR, 1, "direction", "↑", ["k".unicode_at(0)]],
		[NhConst.INPUT_GETDIR, 1, "direction", "UI_CANCEL", [27]],
	]
	for k in cases:
		fake.clear()
		session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": k[1], "b": k[0]}
		await t.process_frame
		if c.prompt_kind() != k[2] or not c._prompt.visible:
			t._fail("prompt bar shows '%s' for b=%d, want %s" % [c.prompt_kind(), k[0], k[2]])
			continue
		var b := _button_by_text(c._prompt, k[3])
		if b == null:
			t._fail("prompt bar %s has no %s button" % [k[2], k[3]])
			continue
		b.pressed.emit()
		if fake.keys != k[4]:
			t._fail("prompt bar %s %s sent %s, want %s" % [k[2], k[3], fake.keys, k[4]])
	await t.process_frame
	if c.prompt_kind() != "" or c._prompt.visible:
		t._fail("prompt bar still shows %s with no key request" % c.prompt_kind())
	# in getpos a click on a neighbouring cell picks it (no step), and Esc
	# cancels the pick instead of opening the in-game menu
	fake.clear()
	session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1, "b": NhConst.INPUT_GETPOS}
	gr.mapper.on_map_clicked(Vector2i(11, 5), MOUSE_BUTTON_LEFT)
	if fake.keys != [] or fake.clicks != [[11, 5, NhConst.CLICK_TRAVEL]]:
		t._fail("getpos click sent keys %s clicks %s, want a click on 11,5" % [fake.keys, fake.clicks])
	fake.clear()
	session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1, "b": NhConst.INPUT_GETPOS}
	t.root.push_input(t._key_event(KEY_ESCAPE, 0))
	await t.process_frame
	if fake.keys != [27] or gr._pause.visible:
		t._fail("Esc in getpos sent %s (menu open: %s), want [27]" % [fake.keys, gr._pause.visible])
	gr._pause.visible = false
	session.pending_request = {}
	await t.process_frame
	print("prompt bar: %d cases" % cases.size())


## Dialogs: the '#' count of a [yn#aq] question (clicked or typed), menu
## paging and select all / none, and a click anywhere closing a text window.
func check_dialogs(gr: Node, session: Node, fake) -> void:
	var dlg = gr.dialogs
	var ask := {"type": NhConst.EV_REQ_YN, "s": "Drop how many?", "s2": "yn#aq", "a": "n".unicode_at(0)}
	fake.clear()
	session._on_request(ask)
	await t.process_frame
	if dlg._count == null:
		t._fail("[yn#aq] question has no count field")
	else:
		dlg._count.value = 3
		var ok := _button_by_text(dlg.panel(), "DIALOG_COUNT_OK")
		if ok:
			ok.pressed.emit()
		if fake.texts != [["3", false]]:
			t._fail("count 3 sent %s, want [[3, false]]" % [fake.texts])
	fake.clear()
	session._on_request(ask)
	await t.process_frame
	for k in [[KEY_1, "1"], [KEY_2, "2"]]:
		t.root.push_input(t._key_event(k[0], k[1].unicode_at(0)))
		await t.process_frame
	t.root.push_input(t._key_event(KEY_ENTER, 0))
	await t.process_frame
	if fake.texts != [["12", false]]:
		t._fail("typed count 12 sent %s, want [[12, false]]" % [fake.texts])
	if dlg.is_open():
		dlg._answer_key(27)
	# menu: paging, select all / none, accept
	var items := []
	for i in 30:
		items.append({"identifier": i + 1, "ch": "a".unicode_at(0) + (i % 26), "text": "item %d" % i})
	fake.clear()
	session._on_request({"type": NhConst.EV_REQ_MENU, "b": NhConst.PICK_ANY, "s": "Pick up what?",
			"items": items})
	await t.process_frame
	var by_text := {}
	for b in dlg.panel().find_children("*", "Button", true, false):
		by_text[b.text] = b
	var ok_menu := true
	for want in ["DIALOG_PAGE_UP", "DIALOG_PAGE_DOWN", "DIALOG_SELECT_ALL", "DIALOG_SELECT_NONE",
			"UI_OK", "UI_CANCEL"]:
		if not by_text.has(want):
			t._fail("long PICK_ANY menu has no %s button" % want)
			ok_menu = false
	if ok_menu:
		by_text["DIALOG_PAGE_DOWN"].pressed.emit()
		by_text["DIALOG_SELECT_ALL"].pressed.emit()
		by_text["DIALOG_SELECT_NONE"].pressed.emit()
		by_text["DIALOG_SELECT_ALL"].pressed.emit()
		by_text["UI_OK"].pressed.emit()
		if fake.menus.size() != 1 or fake.menus[0][0].size() != 30 or fake.menus[0][1]:
			t._fail("select all + OK sent %s, want all 30 items" % [fake.menus])
	elif dlg.is_open():
		dlg._finish_menu(true)
	# a text window the core waits on closes on a click anywhere
	fake.clear()
	session.pending_request = {}
	session._on_event({"type": NhConst.EV_DISPLAY_WINDOW, "a": 5, "b": 1, "c": 1,
			"d": NhConst.NHW_TEXT, "s": "Some text.", "s2": ""})
	await t.process_frame
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	dlg._unhandled_input(m)
	if dlg.is_open() or fake.keys != [27]:
		t._fail("a click did not dismiss the text window (sent %s)" % [fake.keys])
	print("dialogs by mouse: count, menu paging and selection, click to dismiss")


## Clicking an inventory item offers its class's actions; picking one sends
## the command and answers the item prompt with the item's letter (after any
## question of the command's own, which is left to the player).
func check_item_menu(gr: Node, session: Node, fake) -> void:
	var hud = gr.hud
	var saved_table: Dictionary = session.glyph_table
	session.glyph_table = {"symname": PackedStringArray(["S_food", "S_potion", "S_armor"])}
	session.model.set_inventory([
		{"glyph": 0, "ch": "f".unicode_at(0), "identifier": 1, "text": "a food ration"},
		{"glyph": 1, "ch": "g".unicode_at(0), "identifier": 2, "text": "a blue potion"},
		{"glyph": 2, "ch": "h".unicode_at(0), "identifier": 3, "text": "a leather armor"},
	])
	var want_first := {0: "eat", 1: "quaff", 2: "wear"}
	for i in want_first:
		hud.open_item_menu(hud.inventory_item(i), Vector2.ZERO)
		var acts: Array = hud.item_menu_actions()
		if acts.is_empty() or acts[0][0] != want_first[i]:
			t._fail("item %d menu starts with %s, want %s" % [i, acts, want_first[i]])
		var names := []
		for a in acts:
			names.append(a[0])
		if not "drop" in names:
			t._fail("item %d menu has no drop" % i)
		hud._item_menu.hide()
	var table: Array = gr.controls.command_table()
	var cases := [
		# [inventory index, action, a question the command asks first]
		[0, "eat", ""],
		[0, "eat", "There is a lichen corpse here; eat it?"],
		[1, "quaff", ""],
		[2, "wear", ""],
		[1, "dip", ""],
	]
	for k in cases:
		var spec := Commands.action_spec(table, k[1])
		if spec.is_empty():
			continue
		hud.open_item_menu(hud.inventory_item(k[0]), Vector2.ZERO)
		var acts: Array = hud.item_menu_actions()
		var id := -1
		for j in acts.size():
			if acts[j][0] == k[1]:
				id = j
		if id < 0:
			t._fail("item %d menu has no %s" % [k[0], k[1]])
			continue
		fake.clear()
		_command_prompt(session)
		hud._on_item_menu(id)
		hud._item_menu.hide()
		var want := _expect(spec)
		if spec.has("ext"):
			_post_extcmd(session)
		if k[2] != "":
			session._on_request({"type": NhConst.EV_REQ_YN, "s": k[2], "s2": "ynq", "a": "n".unicode_at(0)})
			await t.process_frame
			if not gr.dialogs.is_open():
				t._fail("the command's own question was answered for the player")
			gr.dialogs._answer_key("n".unicode_at(0))
			want[0].append("n".unicode_at(0))
		session._on_request({"type": NhConst.EV_REQ_YN, "s": "What do you want to use? [fgh or ?*]",
				"s2": "", "a": 0})
		await t.process_frame
		var letter: String = hud.inventory_item(k[0]).letter
		want[0].append(letter.unicode_at(0))
		if fake.keys != want[0] or fake.extcmds != want[1]:
			t._fail("item %s %s sent keys %s ext %s, want %s %s"
					% [letter, k[1], fake.keys, fake.extcmds, want[0], want[1]])
		if gr.dialogs.is_open():
			t._fail("the item prompt opened a dialog for %s" % k[1])
			gr.dialogs._answer_key(27)
	# the letter is dropped when the command prompt comes back first
	fake.clear()
	session.expect_item("f")
	session._on_request({"type": NhConst.EV_REQ_KEY, "a": 1, "b": NhConst.INPUT_COMMAND})
	session._on_request({"type": NhConst.EV_REQ_YN, "s": "What do you want to eat? [f or ?*]",
			"s2": "", "a": 0})
	await t.process_frame
	if not fake.keys.is_empty() or not gr.dialogs.is_open():
		t._fail("a stale item letter answered a later prompt (%s)" % [fake.keys])
	if gr.dialogs.is_open():
		gr.dialogs._answer_key(27)
	session.glyph_table = saved_table
	session.model.set_inventory([])
	print("inventory item menu: %d cases" % cases.size())
