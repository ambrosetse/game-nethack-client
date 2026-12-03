extends SceneTree
## Checks an exported build's resources: the illustrated tileset and both
## isometric tilesets (gothic, the default, and the bright one) load from the
## .pck (imported texture, no raw PNG) without falling back.  tests/ is
## excluded from the export, so CI runs this file by its filesystem path:
##
##   godot --headless --main-pack <export>/NetHackGodot.pck \
##         --script "$PWD/godot/tests/check_export.gd"
##
## Exit status 0 = pass.


func _initialize() -> void:
	var failures := 0
	var TileAtlas = load("res://scripts/game/tile_atlas.gd")
	if TileAtlas == null:
		printerr("FAIL: res://scripts/game/tile_atlas.gd not in the pack")
		quit(1)
		return
	for set_name in TileAtlas.ORDER:
		var atlas = TileAtlas.new()
		if not atlas._load_set(set_name):
			printerr("FAIL: tileset '%s' does not load from the pack" % set_name)
			failures += 1
	var preferred = TileAtlas.load_preferred("illustrated", {})
	if preferred.source != "illustrated":
		printerr("FAIL: illustrated tileset fell back to '%s'" % preferred.source)
		failures += 1
	elif preferred.image.get_width() != preferred.columns * preferred.tile_size:
		printerr("FAIL: illustrated atlas is %dpx wide, glyph map says %d columns of %dpx"
				% [preferred.image.get_width(), preferred.columns, preferred.tile_size])
		failures += 1
	for iso_name in TileAtlas.ISO_ORDER:
		var iso = TileAtlas.load_isometric({}, iso_name)
		if iso.source != iso_name:
			printerr("FAIL: isometric tileset '%s' fell back to '%s'" % [iso_name, iso.source])
			failures += 1
		elif iso.image.get_width() != iso.columns * iso.cell_size.x:
			printerr("FAIL: %s atlas is %dpx wide, glyph map says %d columns of %dpx"
					% [iso_name, iso.image.get_width(), iso.columns, iso.cell_size.x])
			failures += 1
	print("export: PASSED" if failures == 0 else "export: FAILED (%d)" % failures)
	quit(1 if failures else 0)
