extends SceneTree
## Headless GDScript checks, run by CI after the assets are generated:
##
##   godot --headless --path godot --import
##   godot --headless --path godot --script res://tests/run_tests.gd
##
## 1. translation coverage: every key in en.po has a non-empty entry in every
##    other locale, and the project lists every locale file;
## 2. CJK font: the bundled font draws every CJK/Hangul/Kana character used
##    by the translations, and the text windows' mono font falls back to it;
## 3. glyph -> tile coverage: when the GDExtension is loaded, every tile atlas
##    map every glyph of the core's glyph table to a cell inside the atlas;
## 4. player-name cleaning (see _check_player_name);
## 5. save-file matching for Continue (see _check_save_names);
## 6. core text: the cases shared with the native test, the native and
##    GDScript translators agreeing on every row, lookup time at scale, and
##    the miss log recording each still-English line once;
## 7. the game scene, with a stand-in for the native game (fake_game.gd):
##    dialogs stay centred (within 4px) before and after a window resize,
##    the map is visible with its camera current after the first map draw
##    (no F2), closing a text window the core blocks on answers it, keys
##    reach Session.send_key with the HUD present, and map clicks step or
##    travel;
## 8. y/n questions: buttons from the core's choices or the prompt, and the
##    keyboard only restricted by the core's own choices;
## 9. tileset: "illustrated" is the default and loads from the imported
##    resources, and settings saved by an older build with "original" move to
##    "illustrated" once while a later explicit choice is kept;
## 10. renderer: isometric is the default, settings saved with "2d" by an
##     older build move to "isometric" once, F2 cycles 2D -> isometric -> 3D;
##     the isometric tileset is "rltiles" (Dungeon) by default, settings saved
##     before it existed move to it once, and a later choice of another set,
##     like animations turned off, is kept;
## 11. isometric view: every isometric atlas loads with its projection
##     fields (the Dungeon one by default), creatures idle (breathe or hover,
##     out of step, only while animations are on), screen <->
##     cell picking round-trips on every cell and diamond edge, a raised wall
##     top picks the wall, cells draw back to front, and in the game scene the
##     view follows the hero and its clicks step, travel and inspect;
## 12. mouse controls (see _check_mouse_controls): the action bar, the
##     frontend buttons, the "All commands" panel against the engine's
##     command table, the count prefix, the direction pad, the getpos and
##     key-wait bars, the '#' count, menus, text windows and the inventory
##     item menu all send what the keyboard would.
##
## Exit status 0 = pass.

const LOCALES := ["en", "zh_TW", "zh_CN", "ko", "ja"]
const CJK_FONT := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
const TileAtlas = preload("res://scripts/game/tile_atlas.gd")
const NhConst = preload("res://scripts/core/nh_const.gd")
const CoreText = preload("res://scripts/core/core_text.gd")
const CORE_TEXT_CASES := "res://tests/core_text_cases.txt"
const CORE_TEXT_FIXTURE := "res://tests/core_text_fixture.txt"
const FakeGame = preload("res://tests/fake_game.gd")
# loaded at run time: dialogs.gd uses the Session autoload
const DIALOGS := "res://scripts/ui/dialogs.gd"
const GAME_ROOT := "res://scripts/game/game_root.gd"
const SETTINGS := "res://scripts/core/settings.gd"
const TEST_SETTINGS := "user://test_settings.cfg"
const MapViewIso = preload("res://scripts/game/map_view_iso.gd")
const DirectionPad = preload("res://scripts/ui/direction_pad.gd")
# loaded at run time: it uses the Session autoload
const MOUSE_TESTS := "res://tests/mouse_tests.gd"

var failures := 0


## Runs after the autoloads (Session, Settings) are in the tree; the scene
## checks need frames, so the run is a coroutine.
func _initialize() -> void:
	_run()


func _run() -> void:
	var translations := _check_translations()
	_check_font(translations)
	_check_glyph_coverage()
	_check_player_name()
	_check_save_names()
	_check_core_text()
	_check_yn_choices()
	_check_tileset()
	_check_renderer_settings()
	_check_isometric()
	_mouse().check_command_table()
	await _check_game_scene()
	print("PASSED" if failures == 0 else "FAILED (%d)" % failures)
	quit(1 if failures else 0)


## 6. core text: the cases shared with native_test --core-text
## (tests/core_text_cases.txt) on the shipped table and on the name fixture;
## with the GDExtension loaded, the native and GDScript translators agree on
## every row of the table; a lookup stays fast on a large synthetic table.
func _check_core_text() -> void:
	var fixture := CoreText.Matcher.new(_read_catalogue(CORE_TEXT_FIXTURE))
	var n := 0
	for line in FileAccess.get_file_as_string(CORE_TEXT_CASES).split("\n"):
		if line.is_empty() or line.begins_with("#"):
			continue
		var c := line.split("\t")
		if c.size() != 4:
			_fail("core_text_cases.txt: bad line %s" % line)
			continue
		var text := _unescape(c[2])
		var want := _unescape(c[3])
		var got := ""
		if c[0] == "fixture":
			got = fixture.translate(text, CoreText.lang_index(c[1]))
		else:
			got = CoreText.translate(text, c[1])
		n += 1
		if got != want:
			_fail("core text [%s %s] %s\n  got  %s\n  want %s" % [c[0], c[1], text, got, want])
	if n == 0:
		_fail("no core-text cases read from " + CORE_TEXT_CASES)
	print("core text: %d cases" % n)
	_check_core_text_native()
	_check_core_text_speed()
	_check_core_text_miss_log()


## The miss log (NETHACK_I18N_MISSLOG) gets each untranslated line once,
## normalised, and never a translated or non-English line.
func _check_core_text_miss_log() -> void:
	var path := "user://test_misslog.txt"
	var saved_log = CoreText._miss_log
	var saved_seen: Dictionary = CoreText._miss_seen
	CoreText._miss_log = FileAccess.open(path, FileAccess.WRITE)
	CoreText._miss_seen = {}
	CoreText.translate("Zyx  untranslated line.\nThis door is locked.", "zh_TW")
	CoreText.translate("Zyx untranslated line.", "ko")
	CoreText.translate("한국어 only", "ko")
	CoreText._miss_log.close()
	CoreText._miss_log = saved_log
	CoreText._miss_seen = saved_seen
	var got := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if Array(got) != ["Zyx untranslated line."]:
		_fail("miss log: got %s" % [got])


## Every row's English (placeholders filled in) through both translators.
func _check_core_text_native() -> void:
	if not ClassDB.class_exists("NetHackGame"):
		print("core text parity: GDExtension not loaded, skipped")
		return
	var game = ClassDB.instantiate("NetHackGame")
	var data = JSON.parse_string(FileAccess.get_file_as_string(CoreText.TABLE_PATH))
	var inputs := []
	for row in data.get("rows", []):
		var en: String = row[0]
		for k in range(1, 16):
			en = en.replace("{%d:t}" % k, "female").replace("{%d:d}" % k, "7") \
					.replace("{%d}" % k, "Agnes")
		inputs.append(en)
	var differ := 0
	for lang in CoreText.LANGS:
		game.set_core_language(lang)
		for text in inputs:
			var native: String = game.core_text(text)
			var script := CoreText.translate(text, lang)
			if native != script:
				differ += 1
				if differ <= 5:
					_fail("core text parity [%s] %s: native %s, GDScript %s"
							% [lang, text, native, script])
	game.set_core_language("en")
	game.free()
	print("core text parity: %d inputs x %d languages, %d differ"
			% [inputs.size(), CoreText.LANGS.size(), differ])


## 2 * ROWS_HALF synthetic rows; the indexed matcher must not scan every pattern.
func _check_core_text_speed() -> void:
	# well above an indexed lookup, well below trying every pattern
	const BOUND_US := 1000.0
	const ROWS_HALF := 5000
	var verbs := ["hit", "miss", "bite", "kick", "zap", "read", "drop", "wield",
			"quaff", "eat", "see", "hear", "feel", "push"]
	var rows := []
	for i in ROWS_HALF:
		rows.append(_synthetic_row("Synthetic message number %d is here." % i))
	# the names the {1:t} captures below hold: a capture must translate
	rows.append(_synthetic_row("newt"))
	rows.append(_synthetic_row("jackal"))
	for i in ROWS_HALF:
		var v: String = verbs[i % verbs.size()]
		match _shape(i):
			0: rows.append(_synthetic_row("You %s the {1:t} number %d with {2}." % [v, i]))
			1: rows.append(_synthetic_row("{1} %ss you number %d!" % [v, i]))
			2: rows.append(_synthetic_row("{1} and %s %d {2}" % [v, i]))
			_: rows.append(_synthetic_row("The {1:t} %ss {2:d} times, %d." % [v, i]))
	var m := CoreText.Matcher.new(rows)
	var msgs := []
	var want := 0
	for k in 2000:
		var i := (k * 7919) % ROWS_HALF
		if k % 6 == 5:
			msgs.append("Nothing in the table looks like message %d at all." % i)
			continue
		want += 1
		if k % 6 == 4:
			msgs.append("Synthetic message number %d is here." % i)
			continue
		var v: String = verbs[i % verbs.size()]
		match _shape(i):
			0: msgs.append("You %s the newt number %d with a dagger." % [v, i])
			1: msgs.append("The gnome lord %ss you number %d!" % [v, i])
			2: msgs.append("You hear a door open and %s %d far away" % [v, i])
			_: msgs.append("The jackal %ss 3 times, %d." % [v, i])
	var translated := 0
	var t0 := Time.get_ticks_usec()
	for k in msgs.size():
		if m.translate(msgs[k], k % 4) != msgs[k]:
			translated += 1
	var us := float(Time.get_ticks_usec() - t0) / msgs.size()
	print("core text speed: %d rows, %d lookups, %.1f us/lookup (bound %.0f)"
			% [rows.size(), msgs.size(), us, BOUND_US])
	if us > BOUND_US:
		_fail("core text lookup %.1f us is over the bound" % us)
	if translated != want:
		_fail("core text speed: %d of %d synthetic messages matched" % [translated, want])


## Pattern shape of synthetic row i: mostly a leading literal, a fifth a
## leading capture, 1 in 100 captures at both ends (the native bench uses the
## same mix).
func _shape(i: int) -> int:
	if i % 100 == 2:
		return 2
	if i % 5 == 1:
		return 1
	return 3 if i % 2 else 0


func _synthetic_row(en: String) -> Array:
	var tr := en.replace(":t}", "}").replace(":d}", "}")
	return [en, "T " + tr, "S " + tr, "K " + tr, "J " + tr]


## A catalogue file (english|zh_TW|zh_CN|ko|ja), read the way
## tools/build_core_text.py reads it.
func _read_catalogue(path: String) -> Array:
	var rows := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.strip_edges().is_empty() or line.begins_with("#"):
			continue
		var cols := line.split("|")
		if cols.size() != 5:
			_fail("%s: bad row %s" % [path, line])
			continue
		var row := [" ".join(cols[0].split(" ", false))]
		for k in range(1, 5):
			row.append(cols[k].strip_edges())
		rows.append(row)
	return rows


func _unescape(s: String) -> String:
	var out := ""
	var i := 0
	while i < s.length():
		if s[i] == "\\" and i + 1 < s.length():
			var n := s[i + 1]
			out += "\n" if n == "n" else ("\t" if n == "t" else n)
			i += 2
		else:
			out += s[i]
			i += 1
	return out


## 8. y/n questions: the buttons offered and the keys the keyboard accepts.
func _check_yn_choices() -> void:
	var Dialogs := load(DIALOGS) as GDScript
	if Dialogs == null:
		_fail("cannot load %s" % DIALOGS)
		return
	var cases := [
		# [prompt, s2, expected buttons]
		["Really quit?", "ynq", "ynq"],
		["Shall I pick a character for you? [ynaq]", "", "ynaq"],
		["What do you want to throw? [a-c or ?*]", "", "abc?*"],
		["What do you want to eat? [fg or ?*]", "", "fg?*"],
		["What do you want to wield? [- ab or ?*]", "", ""],
		["Call it:", "", ""],
		["Continue?", "yn\u001bq", "yn"],
	]
	for c in cases:
		var got: String = Dialogs.yn_choices(c[0], c[1])
		if got != c[2]:
			_fail("yn_choices(%s, %s) = %s, want %s" % [c[0], c[1].c_escape(), got, c[2]])
	var keys := [
		# [s2, key, accepted]
		["ynq", "y", true],
		["ynq", "x", false],
		["ynq", "?", false],
		["", "?", true],
		["", "*", true],
		["", "3", true],
		["", "z", true],
	]
	for k in keys:
		if Dialogs.yn_accepts(k[0], k[1]) != k[2]:
			_fail("yn_accepts(%s, %s) != %s" % [k[0], k[1], k[2]])
	print("y/n choices: %d cases" % (cases.size() + keys.size()))


## 9. tileset default, loading and the settings migration.
func _check_tileset() -> void:
	var SettingsScript := load(SETTINGS) as GDScript
	var fresh: Node = SettingsScript.new()
	if fresh.tileset != "illustrated":
		_fail("default tileset is %s, want illustrated" % fresh.tileset)
	fresh.free()
	var atlas = TileAtlas.load_preferred("illustrated", {})
	if atlas.source != "illustrated":
		_fail("illustrated tileset did not load (got %s)" % atlas.source)
	# Saved by a build before the illustrated set: no [meta] version.
	var old := ConfigFile.new()
	old.set_value("ui", "language", "zh_TW")
	old.set_value("ui", "tileset", "original")
	old.save(TEST_SETTINGS)
	var s: Node = SettingsScript.new()
	s.path = TEST_SETTINGS
	s.load_settings()
	if s.tileset != "illustrated":
		_fail("old 'original' setting not migrated (got %s)" % s.tileset)
	if s.language != "zh_TW":
		_fail("migration lost the language (got %s)" % s.language)
	s.free()
	# The migration was saved, and a later explicit choice survives a restart.
	var again: Node = SettingsScript.new()
	again.path = TEST_SETTINGS
	again.load_settings()
	if again.tileset != "illustrated":
		_fail("migration not saved (got %s)" % again.tileset)
	again.tileset = "original"
	again.save_settings()
	again.free()
	var chosen: Node = SettingsScript.new()
	chosen.path = TEST_SETTINGS
	chosen.load_settings()
	if chosen.tileset != "original":
		_fail("explicit 'original' choice not kept (got %s)" % chosen.tileset)
	chosen.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	print("tileset: default, load and settings migration")


## 10. renderer default, the settings migration from "2d" and the F2 order.
func _check_renderer_settings() -> void:
	var SettingsScript := load(SETTINGS) as GDScript
	var fresh: Node = SettingsScript.new()
	if fresh.renderer != "isometric":
		_fail("default renderer is %s, want isometric" % fresh.renderer)
	fresh.free()
	var cycle := []
	var r := "2d"
	for i in 4:
		r = SettingsScript.next_renderer(r)
		cycle.append(r)
	if cycle != ["isometric", "3d", "2d", "isometric"]:
		_fail("F2 cycle from 2d is %s" % [cycle])
	# [old file contents, renderer after loading, tileset after loading]
	var cases := [
		[{"version": 0, "renderer": "2d", "tileset": "original"}, "isometric", "illustrated"],
		[{"version": 2, "renderer": "2d", "tileset": "original"}, "isometric", "original"],
		[{"version": 2, "renderer": "3d", "tileset": "classic"}, "3d", "classic"],
		[{"version": 3, "renderer": "2d", "tileset": "illustrated"}, "2d", "illustrated"],
		[{"version": 3, "renderer": "bogus", "tileset": "illustrated"}, "isometric", "illustrated"],
	]
	for c in cases:
		var old := ConfigFile.new()
		if c[0].version > 0:
			old.set_value("meta", "version", c[0].version)
		old.set_value("ui", "language", "ko")
		old.set_value("ui", "renderer", c[0].renderer)
		old.set_value("ui", "tileset", c[0].tileset)
		old.save(TEST_SETTINGS)
		var s: Node = SettingsScript.new()
		s.path = TEST_SETTINGS
		s.load_settings()
		if s.renderer != c[1] or s.tileset != c[2] or s.language != "ko":
			_fail("settings %s loaded as renderer %s tileset %s language %s, want %s %s ko"
					% [c[0], s.renderer, s.tileset, s.language, c[1], c[2]])
		s.free()
	# The renderer migration was saved; choosing 2D again afterwards is kept.
	var old := ConfigFile.new()
	old.set_value("meta", "version", 2)
	old.set_value("ui", "renderer", "2d")
	old.save(TEST_SETTINGS)
	var first: Node = SettingsScript.new()
	first.path = TEST_SETTINGS
	first.load_settings()
	first.free()
	var again: Node = SettingsScript.new()
	again.path = TEST_SETTINGS
	again.load_settings()
	if again.renderer != "isometric":
		_fail("renderer migration not saved (got %s)" % again.renderer)
	again.renderer = "2d"
	again.save_settings()
	again.free()
	var chosen: Node = SettingsScript.new()
	chosen.path = TEST_SETTINGS
	chosen.load_settings()
	if chosen.renderer != "2d":
		_fail("explicit '2d' renderer not kept (got %s)" % chosen.renderer)
	chosen.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	print("renderer: default isometric, migration from 2d once, F2 order")
	_check_iso_tileset_settings()


## 10. the isometric tileset: "rltiles" (Dungeon) by default; a file saved
## before it existed moves to it once, and a later choice is kept.
func _check_iso_tileset_settings() -> void:
	var SettingsScript := load(SETTINGS) as GDScript
	var fresh: Node = SettingsScript.new()
	if fresh.iso_tileset != "rltiles":
		_fail("default isometric tileset is %s, want rltiles" % fresh.iso_tileset)
	if not fresh.animations:
		_fail("animations are off by default")
	fresh.free()
	# [version, saved iso_tileset or "" for none, iso_tileset after loading]
	var cases := [
		[0, "", "rltiles"],
		[3, "", "rltiles"],
		[3, "isometric", "rltiles"],
		[4, "isometric", "rltiles"],
		[4, "gothic", "rltiles"],
		[5, "isometric", "isometric"],
		[5, "gothic", "gothic"],
		[5, "rltiles", "rltiles"],
		[5, "bogus", "rltiles"],
	]
	for c in cases:
		var old := ConfigFile.new()
		if c[0] > 0:
			old.set_value("meta", "version", c[0])
		old.set_value("ui", "renderer", "3d")
		if c[1] != "":
			old.set_value("ui", "iso_tileset", c[1])
		old.save(TEST_SETTINGS)
		var s: Node = SettingsScript.new()
		s.path = TEST_SETTINGS
		s.load_settings()
		if s.iso_tileset != c[2] or s.renderer != "3d":
			_fail("settings %s loaded as iso_tileset %s renderer %s, want %s 3d"
					% [c, s.iso_tileset, s.renderer, c[2]])
		s.free()
	# The move was saved; choosing the AI Theme afterwards is kept, and so is
	# turning animations off.
	var old := ConfigFile.new()
	old.set_value("meta", "version", 4)
	old.set_value("ui", "iso_tileset", "gothic")
	old.save(TEST_SETTINGS)
	var first: Node = SettingsScript.new()
	first.path = TEST_SETTINGS
	first.load_settings()
	first.free()
	var saved := ConfigFile.new()
	saved.load(TEST_SETTINGS)
	if saved.get_value("ui", "iso_tileset", "") != "rltiles":
		_fail("isometric tileset migration not saved")
	var again: Node = SettingsScript.new()
	again.path = TEST_SETTINGS
	again.load_settings()
	again.iso_tileset = "gothic"
	again.animations = false
	again.save_settings()
	again.free()
	var chosen: Node = SettingsScript.new()
	chosen.path = TEST_SETTINGS
	chosen.load_settings()
	if chosen.iso_tileset != "gothic":
		_fail("explicit 'gothic' tileset not kept (got %s)" % chosen.iso_tileset)
	if chosen.animations:
		_fail("animations turned off were not kept")
	chosen.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	print("isometric tileset: default rltiles, migration once, choice kept; animations kept")


## 11. the isometric atlases, picking and draw order (no scene needed).
func _check_isometric() -> void:
	for set_name in TileAtlas.ISO_ORDER:
		var each = TileAtlas.load_isometric({}, set_name)
		if each.source != set_name:
			_fail("isometric tileset %s did not load (got %s)" % [set_name, each.source])
			continue
		if TileAtlas.ORDER.has(set_name) or TileAtlas.SETS.has(set_name):
			_fail("the %s atlas is a 2D fallback" % set_name)
		var fields: Dictionary = each.iso
		var data = JSON.parse_string(FileAccess.get_file_as_string(
				TileAtlas.DIR + TileAtlas.ISO_SETS[set_name][1]))
		if fields.anchor != Vector2(data.anchor[0], data.anchor[1]) \
				or fields.step_x != Vector2(data.step_x[0], data.step_x[1]) \
				or fields.step_y != Vector2(data.step_y[0], data.step_y[1]) \
				or each.cell_size != Vector2i(data.cell_size[0], data.cell_size[1]):
			_fail("%s projection fields differ from the glyph map: %s" % [set_name, fields])
		if each.size.x != each.columns * each.cell_size.x:
			_fail("%s atlas is %dpx wide for %d columns of %d"
					% [set_name, each.size.x, each.columns, each.cell_size.x])
		# pixels stay on the GPU; picking reads a one-bit mask the atlas's size
		if each.mask == null or each.mask.get_size() != each.size \
				or each.texture.get_size() != Vector2(each.size):
			_fail("%s atlas keeps no picking mask of its size" % set_name)
		elif "image" in each:
			_fail("%s atlas keeps a CPU copy of its pixels" % set_name)
		# the gothic and Dungeon sets give the view a dark backdrop; the bright one none
		var bg: Color = fields.background
		if (bg.a > 0) != (set_name != "isometric") or (bg.a > 0 and bg.get_luminance() > 0.1):
			_fail("%s background is %s" % [set_name, bg])
	var fallback = TileAtlas.load_preferred("no-such-set", {})
	if TileAtlas.ISO_SETS.has(fallback.source):
		_fail("load_preferred fell back to the %s atlas" % fallback.source)
	if TileAtlas.load_isometric({}, "no-such-set").source != "rltiles":
		_fail("an unknown isometric tileset does not fall back to rltiles")
	var atlas = TileAtlas.load_isometric({})
	if atlas.source != "rltiles":
		_fail("default isometric tileset is %s, want rltiles" % atlas.source)
		return
	var iso: Dictionary = atlas.iso
	var w := NhConst.COLNO
	var h := NhConst.ROWNO
	var half: Vector2 = iso.footprint_size * 0.5
	# [offset from the ground centre, cell offset it lands in]: the diamond's
	# corners and edge midpoints, 1.5px inside and outside.
	var probes := []
	for corner in [[Vector2(half.x, 0), Vector2i(1, -1)], [Vector2(-half.x, 0), Vector2i(-1, 1)],
			[Vector2(0, -half.y), Vector2i(-1, -1)], [Vector2(0, half.y), Vector2i(1, 1)],
			[Vector2(half.x, -half.y) * 0.5, Vector2i(0, -1)],
			[Vector2(half.x, half.y) * 0.5, Vector2i(1, 0)],
			[Vector2(-half.x, half.y) * 0.5, Vector2i(0, 1)],
			[Vector2(-half.x, -half.y) * 0.5, Vector2i(-1, 0)]]:
		var v: Vector2 = corner[0]
		var n := v.normalized() * 1.5
		if v.x != 0 and v.y != 0:
			n = Vector2(signf(v.x) * half.y, signf(v.y) * half.x).normalized() * 1.5
		probes.append([v - n, Vector2i.ZERO])
		probes.append([v + n, corner[1]])
	var none := func(_c, _l): return false
	var bad := 0
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var gp := MapViewIso.ground_point(Vector2(c), iso)
			if MapViewIso.ground_cell(gp, iso) != c:
				bad += 1
			for p in probes:
				if MapViewIso.ground_cell(gp + p[0], iso) != c + p[1]:
					bad += 1
				if MapViewIso.pick(gp + p[0], iso, Vector2(atlas.cell_size), none) != c + p[1]:
					bad += 1
	if bad:
		_fail("isometric picking: %d of %d probes land in the wrong cell"
				% [bad, w * h * (1 + 2 * probes.size())])
	# A raised wall at (5, 5): its top hides the floor of (4, 4), whose
	# diamond is one footprint height higher on screen.
	var wall := Vector2i(5, 5)
	var fh: float = iso.footprint_size.y
	var top: float = iso.anchor.y - iso.wall_height - fh * 0.5
	var opaque := func(c: Vector2i, l: Vector2) -> bool:
		if c == wall:
			return l.y >= top and absf(l.x - iso.anchor.x) < half.x - 1
		var d: float = absf(l.x - iso.anchor.x) / half.x + absf(l.y - iso.anchor.y) / half.y
		return d < 1.0
	var wall_top := MapViewIso.ground_point(Vector2(wall), iso) - Vector2(0, iso.wall_height)
	var got := MapViewIso.pick(wall_top, iso, Vector2(atlas.cell_size), opaque)
	if got != wall:
		_fail("click on the wall top picked %s, want %s" % [got, wall])
	got = MapViewIso.pick(wall_top, iso, Vector2(atlas.cell_size), none)
	if got != wall - Vector2i(1, 1):
		_fail("click above a missing wall picked %s, want %s" % [got, wall - Vector2i(1, 1)])
	got = MapViewIso.pick(MapViewIso.ground_point(Vector2(wall), iso), iso,
			Vector2(atlas.cell_size), opaque)
	if got != wall:
		_fail("click on the wall's base picked %s" % got)
	# Back to front: every cell once, x + y never decreasing, and a wall is
	# drawn after the cells behind it and before the ones in front.
	var order: Array[Vector2i] = MapViewIso.draw_order(w, h)
	var seen := {}
	for c in order:
		seen[c] = true
	if order.size() != w * h or seen.size() != w * h:
		_fail("draw order has %d cells (%d distinct), want %d" % [order.size(), seen.size(), w * h])
	for i in range(1, order.size()):
		if not MapViewIso.in_front(order[i], order[i - 1]):
			_fail("draw order: %s drawn after %s" % [order[i], order[i - 1]])
			break
	var at := order.find(wall)
	for b in [Vector2i(4, 4), Vector2i(4, 5), Vector2i(5, 4)]:
		if order.find(b) > at:
			_fail("cell %s behind the wall is drawn over it" % b)
	for f in [Vector2i(5, 6), Vector2i(6, 5), Vector2i(6, 6)]:
		if order.find(f) < at:
			_fail("the wall is drawn over cell %s in front of it" % f)
	if not MapViewIso.covers_hero(Vector2i(5, 5), Vector2i(6, 6)) \
			or MapViewIso.covers_hero(Vector2i(5, 5), Vector2i(4, 4)):
		_fail("see-through cells around the hero are wrong")
	print("isometric: atlas fields, %d picking probes, draw order" % (w * h * (1 + 2 * probes.size())))


## The first glyph whose isometric glyph-map name is `name`.
func _iso_glyph(name: String) -> int:
	var data = JSON.parse_string(FileAccess.get_file_as_string(
			TileAtlas.DIR + TileAtlas.ISOMETRIC[1]))
	return (data.names as Array).find(name)


## 11. the isometric view in the game scene: shown, centred on the hero, and
## clicks (including on a wall top) reach the mapper as step/travel/inspect.
func _check_iso_view(gr: Node, session: Node, fake) -> void:
	var settings: Node = root.get_node("Settings")
	var view: Node2D = gr.view_iso
	if view == null:
		_fail("game scene has no isometric view")
		return
	settings.renderer = "isometric"
	gr._apply_renderer()
	var model = session.model
	var wall := _iso_glyph("wall")
	var floor_g := _iso_glyph("floor of a room")
	for y in range(3, 12):
		for x in range(6, 24):
			model.set_glyph(x, y, floor_g, 7, floor_g)
	model.set_glyph(14, 9, wall, 7, wall)
	model.set_glyph(11, 6, wall, 7, wall)
	await process_frame
	if not view.is_visible_in_tree() or gr.view_2d.visible or gr.view_3d.visible:
		_fail("isometric renderer: views visible 2d=%s iso=%s 3d=%s"
				% [gr.view_2d.visible, view.visible, gr.view_3d.visible])
	if not view.camera().is_current():
		_fail("isometric camera is not current")
	var iso: Dictionary = gr.iso_atlas.iso
	var want := MapViewIso.ground_point(Vector2(model.hero), iso)
	if view.camera().position.distance_to(want) > 1.0:
		_fail("isometric camera not on the hero: %s, want %s" % [view.camera().position, want])
	if not view._see_through(Vector2i(11, 6), wall):
		_fail("wall in front of the hero is not see-through")
	# with the core's glyph table (here a small one: the fake game has none)
	# a see-through cell has the room floor drawn under it, so the set's dark
	# backdrop never shows through as a hole, and creatures stay solid
	var names: Array = JSON.parse_string(FileAccess.get_file_as_string(
			TileAtlas.DIR + TileAtlas.ISOMETRIC[1])).names
	var cats := PackedInt32Array()
	var syms := PackedStringArray()
	cats.resize(names.size())
	syms.resize(names.size())
	var pet := _iso_glyph("tame kitten")
	cats[wall] = NhConst.Category.CMAP
	cats[floor_g] = NhConst.Category.CMAP
	syms[floor_g] = "S_room"
	cats[pet] = NhConst.Category.PET
	var kept: Dictionary = view.glyph_table
	view.set_glyph_table({"category": cats, "symname": syms})
	if not view._see_through(Vector2i(11, 6), wall):
		_fail("wall in front of the hero is not see-through with a glyph table")
	if view._floor_under() != floor_g:
		_fail("see-through cells get floor %d, want the room floor %d"
				% [view._floor_under(), floor_g])
	model.set_glyph(11, 6, pet, 7, floor_g)
	if view._see_through(Vector2i(11, 6), pet):
		_fail("a pet in front of the hero is see-through")
	model.set_glyph(11, 6, wall, 7, wall)
	await _check_idle(view, model, cats, syms, pet, floor_g)
	view.set_glyph_table(kept)
	# every set opens at the scale of a 64 px cell, and zooms out to a level
	var scale: float = MapViewIso.REFERENCE_STEP / iso.step_x.x
	if absf(view.camera().zoom.x - scale * view.zoom_level()) > 1e-4:
		_fail("isometric zoom %s is not the set's scale %s" % [view.camera().zoom.x, scale])
	var level_w: float = MapViewIso.MIN_ZOOM * MapViewIso.REFERENCE_STEP * 2.0 * (80 + 21) * 0.5
	var level_h: float = MapViewIso.MIN_ZOOM * MapViewIso.REFERENCE_STEP * 0.5 * (80 + 21)
	if level_w > 1280 - gr.hud.INVENTORY_WIDTH or level_h > 720 - gr.hud.LOG_BOTTOM - 80:
		_fail("a whole level (%dx%d px at the least zoom) does not fit at 1280x720"
				% [level_w, level_h])
	var was: float = view.zoom_level()
	for i in 40:
		view.zoom_by(1.0 / 1.1)
	if absf(view.zoom_level() - MapViewIso.MIN_ZOOM) > 1e-4:
		_fail("isometric zoom stops at %s, not %s" % [view.zoom_level(), MapViewIso.MIN_ZOOM])
	view.zoom_by(was / view.zoom_level())
	if view.cell_at(MapViewIso.ground_point(Vector2(14, 9), iso) - Vector2(0, iso.wall_height)) \
			!= Vector2i(14, 9):
		_fail("isometric click on a wall top did not pick the wall")
	var top := MapViewIso.ground_point(Vector2(14, 9), iso) - Vector2(0, iso.wall_height)
	var cases := [
		# [screen point in the view, button, expected keys, expected clicks]
		[MapViewIso.ground_point(Vector2(11, 5), iso), MOUSE_BUTTON_LEFT, ["l".unicode_at(0)], []],
		[MapViewIso.ground_point(Vector2(9, 6), iso), MOUSE_BUTTON_LEFT, ["b".unicode_at(0)], []],
		[MapViewIso.ground_point(Vector2(20, 8), iso), MOUSE_BUTTON_LEFT, [], [[20, 8, NhConst.CLICK_TRAVEL]]],
		[MapViewIso.ground_point(Vector2(20, 8), iso), MOUSE_BUTTON_RIGHT, [], [[20, 8, NhConst.CLICK_INSPECT]]],
		[top, MOUSE_BUTTON_RIGHT, [], [[14, 9, NhConst.CLICK_INSPECT]]],
	]
	for c in cases:
		fake.keys.clear()
		fake.clicks.clear()
		session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1}
		var screen: Vector2 = view.get_global_transform_with_canvas() * c[0]
		var m := InputEventMouseButton.new()
		m.button_index = c[1]
		m.pressed = true
		m.position = screen
		m.global_position = screen
		view._unhandled_input(m)
		await process_frame
		if fake.keys != c[2] or fake.clicks != c[3]:
			_fail("isometric click %s at %s sent keys %s clicks %s, want %s %s"
					% [c[1], c[0], fake.keys, fake.clicks, c[2], c[3]])
	session.pending_request = {}
	if view._order != MapViewIso.draw_order(model.width, model.height):
		_fail("isometric view does not draw in draw_order")
	print("isometric view: shown, follows the hero, %d clicks" % cases.size())


## Idle motion: creatures breathe, floaters hover, neighbours move out of
## step, and with animations off nothing moves and nothing keeps redrawing.
func _check_idle(view: Node2D, model, cats: PackedInt32Array,
		syms: PackedStringArray, pet: int, floor_g: int) -> void:
	var eye := _iso_glyph("floating eye")
	cats[eye] = NhConst.Category.MONSTER
	syms[eye] = "S_EYE"
	syms[pet] = "S_FELINE"
	view.set_glyph_table({"category": cats, "symname": syms})
	if view.idle_kind(pet) != MapViewIso.Idle.BREATHE \
			or view.idle_kind(eye) != MapViewIso.Idle.HOVER \
			or view.idle_kind(floor_g) != MapViewIso.Idle.NONE:
		_fail("idle kinds: pet %d eye %d floor %d"
				% [view.idle_kind(pet), view.idle_kind(eye), view.idle_kind(floor_g)])
	var lo := 1e9
	var hi := -1e9
	for i in 60:
		var v := MapViewIso.idle_lift(MapViewIso.Idle.BREATHE, i * 0.05, Vector2i(3, 4))
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if lo < 0.0 or hi > MapViewIso.BREATH_PX + 1e-4 or hi - lo < MapViewIso.BREATH_PX * 0.5:
		_fail("breathing lifts %s..%s, want within 0..%s and moving" % [lo, hi, MapViewIso.BREATH_PX])
	if MapViewIso.idle_lift(MapViewIso.Idle.NONE, 1.0, Vector2i(3, 4)) != 0.0:
		_fail("a glyph that does not idle is lifted")
	var same := 0
	for x in 10:
		if absf(MapViewIso.cell_phase(Vector2i(x, 5)) - MapViewIso.cell_phase(Vector2i(x + 1, 5))) < 0.05:
			same += 1
	if same > 1:
		_fail("neighbouring cells idle in step (%d of 10)" % same)
	model.set_glyph(12, 7, pet, 7, floor_g)
	model.set_glyph(13, 7, eye, 7, floor_g)
	var seen: PackedByteArray = model.visible.duplicate()
	model.visible[model.index(12, 7)] = 1
	model.visible[model.index(13, 7)] = 1
	view.animate = true
	view.queue_redraw()
	await process_frame
	await process_frame
	if view.animated_cells < 2:
		_fail("%d animated cells drawn with a pet and an eye in view" % view.animated_cells)
	var t0: float = view.anim_time
	await process_frame
	await process_frame
	if view.anim_time <= t0:
		_fail("idle time does not advance with animations on")
	view.animate = false
	await process_frame
	await process_frame
	var t1: float = view.anim_time
	await process_frame
	if view.animated_cells != 0 or view.anim_time != t1:
		_fail("animations off: %d animated cells, time %s -> %s"
				% [view.animated_cells, t1, view.anim_time])
	view.animate = true
	model.visible = seen
	model.set_glyph(12, 7, floor_g, 7, floor_g)
	model.set_glyph(13, 7, floor_g, 7, floor_g)
	print("isometric idle: breathe and hover, out of step, still when disabled")


## 10. F2 in the game scene cycles 2D -> isometric -> 3D and shows that view.
func _check_f2_cycle(gr: Node, settings: Node) -> void:
	var saved_path: String = settings.path
	settings.path = TEST_SETTINGS
	settings.renderer = "2d"
	gr._apply_renderer()
	var got := []
	for i in 3:
		root.push_input(_key_event(KEY_F2, 0))
		await process_frame
		var shown := []
		for pair in [["2d", gr.view_2d], ["isometric", gr.view_iso], ["3d", gr.view_3d]]:
			if pair[1].visible:
				shown.append(pair[0])
		got.append([settings.renderer, shown])
	var want := [["isometric", ["isometric"]], ["3d", ["3d"]], ["2d", ["2d"]]]
	if got != want:
		_fail("F2 cycle gave %s, want %s" % [got, want])
	var saved := ConfigFile.new()
	saved.load(TEST_SETTINGS)
	if saved.get_value("ui", "renderer", "") != "2d":
		_fail("F2 choice not saved (file has %s)" % saved.get_value("ui", "renderer", ""))
	settings.path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	print("F2: 2d -> isometric -> 3d -> 2d, saved")


## 7. the game scene with a fake native game.
func _check_game_scene() -> void:
	var session: Node = root.get_node_or_null("Session")
	var settings: Node = root.get_node_or_null("Settings")
	if session == null or settings == null:
		_fail("Session/Settings autoloads missing")
		return
	var fake := FakeGame.new()
	var saved_game: Node = session.game
	session.game = fake
	settings.renderer = "2d"
	settings.number_pad = false
	var model = session.model
	model.number_pad = false
	model.reset()
	var gr: Node = (load(GAME_ROOT) as GDScript).new()
	root.add_child(gr)
	await process_frame
	# without the extension the scene reports it; the checks need it closed
	gr._error.visible = false
	await _check_dialog_centring(gr, session)
	await _check_first_draw(gr, model)
	await _check_text_window_answer(gr, session, fake)
	await _check_keys(gr, session, fake)
	await _check_yn_keys(gr, session, fake)
	await _check_clicks(gr, session, fake)
	await _check_iso_view(gr, session, fake)
	await _check_f2_cycle(gr, settings)
	await _mouse().check_scene(gr, session, settings, fake)
	gr.queue_free()
	await process_frame
	session.game = saved_game
	session.pending_request = {}
	fake.free()


func _centre_error(c: Control) -> float:
	var r := c.get_global_rect()
	var vp := c.get_viewport_rect()
	return (r.get_center() - vp.get_center()).length()


func _check_dialog_centring(gr: Node, session: Node) -> void:
	session.request.emit({"type": NhConst.EV_REQ_YN, "s": "Really quit?", "s2": "ynq", "a": 0})
	await process_frame
	await process_frame
	var dlg = gr.dialogs
	if not dlg.is_open():
		_fail("y/n request did not open a dialog")
		return
	var buttons: Array = dlg.panel().find_children("*", "Button", true, false)
	if buttons.size() != 3:
		_fail("y/n dialog for [ynq] has %d buttons, want 3" % buttons.size())
	var panels: Array = [dlg.panel()]
	for p in gr.overlay_panels():
		if p != null:
			panels.append(p)
	for p in panels:
		p.visible = true
	await process_frame
	await process_frame
	for p in panels:
		var e := _centre_error(p)
		if e > 4.0:
			_fail("%s is %.1fpx off centre" % [p.name, e])
	var old := root.size
	root.size = Vector2i(1600, 700)
	await process_frame
	await process_frame
	await process_frame
	if root.size != Vector2i(1600, 700):
		print("dialog centring: window cannot be resized here; resize check skipped")
	else:
		for p in panels:
			var e := _centre_error(p)
			if e > 4.0:
				_fail("%s is %.1fpx off centre after a resize" % [p.name, e])
	root.size = old
	for p in panels:
		if p != dlg.panel():
			p.visible = false
	# answer the dialog so it closes (no Session request is pending)
	dlg._panel.visible = false
	await process_frame
	print("dialog centring: %d panels" % panels.size())


func _check_first_draw(gr: Node, model) -> void:
	var view: Node2D = gr.view_2d
	model.set_vision(model.width, model.height, 10, 5, "")
	# the first glyph the atlas can draw
	var g := 0
	while gr.atlas.cell_of(g) < 0 and g < gr.atlas.cells.size():
		g += 1
	model.set_glyph(10, 5, g, 7, g)
	model.set_glyph(11, 5, g, 7, g)
	await process_frame
	if not view.has_drawn():
		_fail("map view did not draw the first glyph")
	if not view.is_visible_in_tree():
		_fail("map not visible after the first draw")
	if not view.camera().is_current():
		_fail("map camera is not current after the first draw")
	var want: Vector2 = (Vector2(10, 5) + Vector2(0.5, 0.5)) * gr.atlas.tile_size
	if view.camera().position.distance_to(want) > 1.0:
		_fail("camera not centred on the hero: %s, want %s" % [view.camera().position, want])
	print("first draw: map visible, camera current")


func _key_event(keycode: int, unicode: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = keycode
	k.unicode = unicode
	k.pressed = true
	return k


## A text window the core blocks on (the intro "legacy" text at the start of
## every new game) is itself the request: the port posts DISPLAY_WINDOW or
## DISPLAY_FILE with c=1 and waits for a key, with no REQ_KEY after it.
## Closing it must send that key, or the core never reaches its first command
## prompt and no movement key or map click is ever accepted.
func _check_text_window_answer(gr: Node, session: Node, fake) -> void:
	for ev_type in [NhConst.EV_DISPLAY_WINDOW, NhConst.EV_DISPLAY_FILE]:
		fake.keys.clear()
		fake.clicks.clear()
		session.pending_request = {}
		session._on_event({"type": ev_type, "a": 5, "b": 1, "c": 1, "d": NhConst.NHW_TEXT,
				"s": "It is written in the Book of Tyr:", "s2": "legacy"})
		await process_frame
		if not gr.dialogs.is_open():
			_fail("text window %d did not open a dialog" % ev_type)
			continue
		root.push_input(_key_event(KEY_ENTER, 0))
		await process_frame
		if gr.dialogs.is_open():
			_fail("Enter did not close text window %d" % ev_type)
		if fake.keys != [27]:
			_fail("closing text window %d sent %s to the core, want [27]" % [ev_type, fake.keys])
		# the core then reaches its command prompt: keys and clicks get through
		fake.keys.clear()
		session._on_request({"type": NhConst.EV_REQ_KEY, "a": 1})
		root.push_input(_key_event(KEY_LEFT, 0))
		await process_frame
		if fake.keys != ["h".unicode_at(0)]:
			_fail("after text window %d, Left reached send_key as %s, want [h]" % [ev_type, fake.keys])
		session._on_request({"type": NhConst.EV_REQ_KEY, "a": 1})
		gr.mapper.on_map_clicked(Vector2i(30, 12), MOUSE_BUTTON_LEFT)
		if fake.clicks.size() != 1:
			_fail("after text window %d, a far click sent %s, want one travel click"
					% [ev_type, fake.clicks])
	session.pending_request = {}
	print("text windows: closing one answers the core")


func _check_keys(gr: Node, session: Node, fake) -> void:
	if gr.hud == null or not gr.hud.is_inside_tree():
		_fail("HUD missing from the game scene")
	var cases := [
		# [keycode, unicode, expected key]
		[KEY_H, "h".unicode_at(0), "h".unicode_at(0)],
		[KEY_LEFT, 0, "h".unicode_at(0)],
		[KEY_KP_8, 0, "k".unicode_at(0)],
		[KEY_S, "s".unicode_at(0), "s".unicode_at(0)],
		[KEY_PERIOD, ".".unicode_at(0), ".".unicode_at(0)],
	]
	for c in cases:
		fake.keys.clear()
		session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1}
		root.push_input(_key_event(c[0], c[1]))
		await process_frame
		if fake.keys != [c[2]]:
			_fail("key %s reached send_key as %s, want [%d]"
					% [OS.get_keycode_string(c[0]), fake.keys, c[2]])
	var focused := root.gui_get_focus_owner()
	if focused != null:
		_fail("%s keeps keyboard focus" % focused.name)
	session.pending_request = {}
	print("keys: %d cases reach Session.send_key" % cases.size())


## Keys typed into an open y/n dialog: getobj prompts (no choice string) take
## any key, a [yn] question only its own answers (Escape always cancels).
func _check_yn_keys(gr: Node, session: Node, fake) -> void:
	var cases := [
		# [prompt, s2, keycode, unicode, expected keys]
		["What do you want to eat? [fg or ?*]", "", KEY_QUESTION, "?".unicode_at(0), ["?".unicode_at(0)]],
		["What do you want to eat? [fg or ?*]", "", KEY_ASTERISK, "*".unicode_at(0), ["*".unicode_at(0)]],
		["What do you want to eat? [fg or ?*]", "", KEY_2, "2".unicode_at(0), ["2".unicode_at(0)]],
		["What do you want to eat? [fg or ?*]", "", KEY_Z, "z".unicode_at(0), ["z".unicode_at(0)]],
		["Really quit?", "yn", KEY_X, "x".unicode_at(0), []],
		["Really quit?", "yn", KEY_Y, "y".unicode_at(0), ["y".unicode_at(0)]],
	]
	for c in cases:
		fake.keys.clear()
		session.request.emit({"type": NhConst.EV_REQ_YN, "s": c[0], "s2": c[1], "a": 0})
		await process_frame
		if not gr.dialogs.is_open():
			_fail("y/n request %s did not open a dialog" % c[0])
			continue
		root.push_input(_key_event(c[2], c[3]))
		await process_frame
		if fake.keys != c[4]:
			_fail("key %s in y/n %s [%s] sent %s, want %s" % [String.chr(c[3]), c[0], c[1], fake.keys, c[4]])
		if gr.dialogs.is_open():
			root.push_input(_key_event(KEY_ESCAPE, 0))
			await process_frame
	session.pending_request = {}
	print("y/n keys: %d cases" % cases.size())


func _check_clicks(gr: Node, session: Node, fake) -> void:
	var view: Node2D = gr.view_2d
	var tile: float = gr.atlas.tile_size
	var cases := [
		# [cell, button, expected keys, expected clicks]
		[Vector2i(11, 5), MOUSE_BUTTON_LEFT, ["l".unicode_at(0)], []],
		[Vector2i(9, 6), MOUSE_BUTTON_LEFT, ["b".unicode_at(0)], []],
		[Vector2i(20, 8), MOUSE_BUTTON_LEFT, [], [[20, 8, NhConst.CLICK_TRAVEL]]],
		[Vector2i(20, 8), MOUSE_BUTTON_RIGHT, [], [[20, 8, NhConst.CLICK_INSPECT]]],
	]
	# The headless display server drops pushed mouse events before they reach
	# _unhandled_input, so the event goes to the map view's handler directly;
	# the screen -> cell conversion and the mapper are still exercised.
	await process_frame
	for c in cases:
		fake.keys.clear()
		fake.clicks.clear()
		session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 1}
		var local := (Vector2(c[0]) + Vector2(0.5, 0.5)) * tile
		var screen: Vector2 = view.get_global_transform_with_canvas() * local
		var m := InputEventMouseButton.new()
		m.button_index = c[1]
		m.pressed = true
		m.position = screen
		m.global_position = screen
		view._unhandled_input(m)
		await process_frame
		if fake.keys != c[2] or fake.clicks != c[3]:
			_fail("click %s on %s sent keys %s clicks %s, want %s %s"
					% [c[1], c[0], fake.keys, fake.clicks, c[2], c[3]])
	# without a position-capable key request the travel key goes first and the
	# click answers the position prompt it opens
	fake.keys.clear()
	fake.clicks.clear()
	session.pending_request = {"type": NhConst.EV_REQ_KEY, "a": 0}
	gr.mapper.on_map_clicked(Vector2i(20, 8), MOUSE_BUTTON_LEFT)
	session.request.emit({"type": NhConst.EV_REQ_KEY, "a": 1})
	if fake.keys != ["_".unicode_at(0)] or fake.clicks != [[20, 8, NhConst.CLICK_TRAVEL]]:
		_fail("travel via '_' sent keys %s clicks %s" % [fake.keys, fake.clicks])
	session.pending_request = {}
	print("clicks: %d cases" % (cases.size() + 1))


## 4. player names: ',' and ':' never reach NETHACKOPTIONS (same cases as
##    native_test.cpp's check of nhb::clean_player_name).
func _check_player_name() -> void:
	var cases := {
		"tester": "tester",
		"Bob,!autopickup": "Bob!autopickup",
		"x,windowtype:tty": "xwindowtypetty",
		"  a\tb\n ": "ab",
		",:": "",
	}
	for k in cases:
		var got := NhConst.clean_player_name(k)
		if got != cases[k]:
			_fail("clean_player_name(%s) = %s, want %s" % [k, got, cases[k]])


## 5. Continue: a save only counts for the player name NetHack restores it
##    for (set_savefile_name() in src/files.c, Unix and Windows forms).
func _check_save_names() -> void:
	var cases := [
		# [file, name, expected]
		["1000A", "A", true],
		["1000A", "B", false],
		["1000AB", "B", false],
		["1000B", "B", true],
		["A", "A", false],
		["x1000A", "A", false],
		["1000Mr_X", "Mr X", true],
		["1000a_b", "a.b", true],
		["1000Bob", "Bob-Val-hum", true],
		["1000Bob", "Bob,", true],
		["1000Bob", "", false],
		["A.NetHack-saved-game", "A", true],
		["A.NetHack-saved-game", "B", false],
		["Mr%20X.NetHack-saved-game", "Mr X", true],
		["p1.NetHack-saved-game", "p1", true],
		["%FF%FFFFFFA9.NetHack-saved-game", "é", true],
		["%FF%FFa.NetHack-saved-game", "éa", true],
		["%FFFFFFC3%FFFFFFA9.NetHack-saved-game", "é", false],
		["Bob.NetHack-saved-game", "Bob-Val", true],
		# ZLIB_COMP builds: docompress_file() appends ".gz"
		["1000A.gz", "A", true],
		["1000A.gz", "B", false],
		["1000Mr_X.gz", "Mr X", true],
		["1000a_gz.gz", "a.gz", true],
		["1000a_gz", "a.gz", true],
		["A.gz", "A", false],
		[".gz", "A", false],
		["A.NetHack-saved-game.gz", "A", true],
		["A.NetHack-saved-game.gz", "B", false],
		["a.gz.NetHack-saved-game.gz", "a.gz", true],
	]
	for c in cases:
		var got := NhConst.is_save_for(c[0], c[1])
		if got != c[2]:
			_fail("is_save_for(%s, %s) = %s, want %s" % [c[0], c[1], got, c[2]])
	var long := "abcdefghijklmnopqrstuvwxyz0123456789"
	if NhConst.core_player_name(long) != long.substr(0, NhConst.PL_NSIZ - 1):
		_fail("core_player_name does not cut at PL_NSIZ - 1 bytes")


var _mouse_tests


func _mouse():
	if _mouse_tests == null:
		_mouse_tests = (load(MOUSE_TESTS) as GDScript).new(self)
	return _mouse_tests


func _fail(msg: String) -> void:
	failures += 1
	printerr("FAIL: " + msg)


## Minimal .po reader (single-line msgid/msgstr, as tools/build_locale.py
## writes them).  The imported resources are hashed OptimizedTranslations
## that cannot list their keys, so the source files are read instead.
static func _read_po(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var key := ""
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.begins_with("msgid "):
			key = line.substr(6).trim_prefix("\"").trim_suffix("\"").c_unescape()
		elif line.begins_with("msgstr ") and not key.is_empty():
			out[key] = line.substr(7).trim_prefix("\"").trim_suffix("\"").c_unescape()
			key = ""
	return out


func _check_translations() -> Array:
	var out := []
	var listed: PackedStringArray = ProjectSettings.get_setting(
			"internationalization/locale/translations", PackedStringArray())
	var by_locale := {}
	for loc in LOCALES:
		var path := "res://locale/%s.po" % loc
		if not path in listed:
			_fail("%s is not listed in project.godot translations" % path)
		if load(path) == null:
			_fail("Godot cannot load " + path)
		var entries := _read_po(path)
		if entries.is_empty():
			_fail("cannot read " + path)
			continue
		by_locale[loc] = entries
		out.append(entries)
	if not by_locale.has("en"):
		return out
	var keys: Array = by_locale["en"].keys()
	if keys.size() < 50:
		_fail("en.po has only %d keys" % keys.size())
	for loc in by_locale:
		var entries: Dictionary = by_locale[loc]
		for key in keys:
			if String(entries.get(key, "")).strip_edges().is_empty():
				_fail("%s: missing translation for %s" % [loc, key])
	print("translations: %d keys x %d locales" % [keys.size(), by_locale.size()])
	return out


func _check_font(translations: Array) -> void:
	var font: Font = null
	if ResourceLoader.exists(CJK_FONT):
		font = load(CJK_FONT) as Font
	elif FileAccess.file_exists(CJK_FONT):
		var ff := FontFile.new()
		if ff.load_dynamic_font(CJK_FONT) == OK:
			font = ff
	if font == null:
		_fail("CJK font missing: run tools/fetch_fonts.py")
		return
	var missing := {}
	var checked := 0
	for entries in translations:
		for text in (entries as Dictionary).values():
			for i in String(text).length():
				var c: int = String(text).unicode_at(i)
				if c < 0x2E80:
					continue
				checked += 1
				if not font.has_char(c):
					missing[c] = true
	for c in missing:
		_fail("CJK font has no glyph for U+%04X" % c)
	print("font: %d CJK characters checked" % checked)
	# the direction pad's arrows come from the CJK fallback font
	for i in DirectionPad.ARROWS.length():
		if not font.has_char(DirectionPad.ARROWS.unicode_at(i)):
			_fail("CJK font has no glyph for direction arrow U+%04X" % DirectionPad.ARROWS.unicode_at(i))
	# text windows (help, legacy, tombstone) use dialogs.gd's mono font
	var Dialogs := load(DIALOGS) as GDScript
	var mono: Font = Dialogs._mono() if Dialogs else null
	for ch in ["\u5929", "\ud55c", "\u3042"]:
		if mono == null or not mono.has_char(ch.unicode_at(0)):
			_fail("text-window font has no glyph for U+%04X" % ch.unicode_at(0))


func _check_glyph_coverage() -> void:
	if not ClassDB.class_exists("NetHackGame"):
		print("glyph coverage: GDExtension not loaded, skipped "
				+ "(tools/check_glyph_coverage.py covers the atlases)")
		return
	var game = ClassDB.instantiate("NetHackGame")
	var table: Dictionary = game.get_glyph_table()
	game.free()
	var count := int(table.get("count", 0))
	if count <= 0:
		_fail("empty glyph table")
		return
	for set_name in TileAtlas.ORDER + TileAtlas.ISO_ORDER:
		var atlas = TileAtlas.new()
		var loaded: bool = atlas._load_files(set_name, TileAtlas.ISO_SETS[set_name]) \
				if TileAtlas.ISO_SETS.has(set_name) else atlas._load_set(set_name)
		if not loaded:
			_fail("tileset '%s' missing: run tools/make_tileset.py, " % set_name
					+ "tools/make_illustrated_tileset.py, tools/make_isometric_tileset.py, "
					+ "tools/make_gothic_tileset.py and tools/convert_share_tiles.py")
			continue
		if atlas.cells.size() < count:
			_fail("%s: %d cells for %d glyphs" % [set_name, atlas.cells.size(), count])
		var grid: Vector2i = atlas.grid_size()
		var bad := 0
		for g in count:
			var a: Vector2i = atlas.atlas_coords(g)
			if a.x < 0 or a.x >= grid.x or a.y < 0 or a.y >= grid.y:
				bad += 1
		if bad:
			_fail("%s: %d glyphs map outside the atlas" % [set_name, bad])
		print("glyph coverage (%s): %d glyphs" % [set_name, count])
