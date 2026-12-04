extends RefCounted
## Loads a glyph atlas: tiles*.png plus glyph_map*.json (tools/make_tileset.py,
## tools/make_illustrated_tileset.py or tools/convert_share_tiles.py).
##
## The preferred set is Settings.tileset; when it is missing the other sets are
## tried in ORDER, and when all are missing a flat-colour atlas is built
## from the core's glyph table so the game stays playable.
##
## The isometric sets (tools/make_rltiles_iso_tileset.py, the default,
## tools/make_gothic_tileset.py and tools/make_isometric_tileset.py) are
## loaded only by load_isometric() for
## the isometric view.  They are not in SETS or ORDER, so they are never a
## fallback for the 2D or 3D views, which draw square tiles.

const NhConst = preload("res://scripts/core/nh_const.gd")
const DIR := "res://assets/tiles/"
const SETS := {
	"illustrated": ["tiles_illustrated.png", "glyph_map_illustrated.json"],
	"original": ["tiles.png", "glyph_map.json"],
	"classic": ["tiles_classic.png", "glyph_map_classic.json"],
}
## Tried in this order after the preferred set.
const ORDER := ["illustrated", "original", "classic"]
const ISOMETRIC := ["tiles_isometric.png", "glyph_map_isometric.json"]
const ISO_SETS := {
	"rltiles": ["tiles_rltiles.png", "glyph_map_rltiles.json"],
	"gothic": ["tiles_gothic.png", "glyph_map_gothic.json"],
	"isometric": ISOMETRIC,
}
## Tried in this order after the preferred isometric set.
const ISO_ORDER := ["rltiles", "gothic", "isometric"]
## The alpha from which a pixel counts as drawn, in `mask`.
const OPAQUE := 0.5

var texture: Texture2D
## The atlas's size in pixels.  Its pixels live only in `texture`, on the
## GPU; for picking, `mask` keeps one bit a pixel: drawn (alpha at least
## OPAQUE) or not.
var size := Vector2i.ZERO
var mask: BitMap
var tile_size := 32
var columns := 100
var cells := PackedInt32Array()
var source := ""
## One atlas cell; tile_size square except in an isometric atlas.
var cell_size := Vector2i(32, 32)
## Isometric atlases only: where a map square's diamond sits in a cell and
## how cells step across the screen, read from the glyph map:
##   footprint_size, footprint_origin, anchor, step_x, step_y (Vector2),
##   wall_height (float), draw_order (String), background (Color: what the
##   view shows where no cell is drawn; transparent when the map gives none).
var iso := {}
var _meta := {}


static func load_preferred(preferred: String, glyph_table: Dictionary) -> RefCounted:
	var atlas = new()
	var order := [preferred]
	for name in ORDER:
		if name != preferred:
			order.append(name)
	for name in order:
		if atlas._load_set(name):
			if name != preferred:
				push_warning("tileset '%s' failed to load, using '%s'" % [preferred, name])
			return atlas
	push_warning("no tileset loaded, using flat colours")
	atlas._build_fallback(glyph_table)
	return atlas


## The preferred isometric atlas (Settings.iso_tileset), else the other
## isometric set, else flat diamonds built from the glyph table when none
## loads or its glyph map lacks the projection fields.
static func load_isometric(glyph_table: Dictionary, preferred := "rltiles") -> RefCounted:
	var order := [preferred]
	for name in ISO_ORDER:
		if name != preferred:
			order.append(name)
	for name in order:
		var candidate = new()
		if candidate._load_files(name, ISO_SETS.get(name, [])) and candidate._read_iso():
			if name != preferred:
				push_warning("isometric tileset '%s' failed to load, using '%s'"
						% [preferred, name])
			return candidate
	push_warning("isometric tileset failed to load, using flat diamonds")
	var atlas = new()
	atlas._build_iso_fallback(glyph_table)
	return atlas


func _load_set(name: String) -> bool:
	return _load_files(name, SETS.get(name, []))


func _load_files(name: String, files: Array) -> bool:
	if files.is_empty():
		return false
	var map_path: String = DIR + files[1]
	if not FileAccess.file_exists(map_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if not _load_texture(DIR + files[0]):
		return false
	tile_size = int(data.get("tile_size", 32))
	var cs = data.get("cell_size", [tile_size, tile_size])
	cell_size = Vector2i(tile_size, tile_size)
	if typeof(cs) == TYPE_ARRAY and cs.size() == 2:
		cell_size = Vector2i(int(cs[0]), int(cs[1]))
	columns = int(data.get("columns", 100))
	cells = PackedInt32Array(data.get("cells", []))
	_meta = data
	source = name
	return true


static func _vec(v) -> Vector2:
	if typeof(v) != TYPE_ARRAY or v.size() != 2:
		return Vector2.INF
	return Vector2(float(v[0]), float(v[1]))


## Reads the projection fields of an isometric glyph map into `iso`.
func _read_iso() -> bool:
	var fp = _meta.get("footprint", {})
	if typeof(fp) != TYPE_DICTIONARY:
		return false
	iso = {
		"footprint_size": _vec(fp.get("size")),
		"footprint_origin": _vec(fp.get("origin")),
		"anchor": _vec(_meta.get("anchor")),
		"step_x": _vec(_meta.get("step_x")),
		"step_y": _vec(_meta.get("step_y")),
		"wall_height": float(_meta.get("wall_height", 0)),
		"draw_order": str(_meta.get("draw_order", "")),
		"background": _color(_meta.get("background")),
	}
	if _meta.get("projection", "") != "isometric" or iso.draw_order != "x+y":
		return false
	for k in ["footprint_size", "footprint_origin", "anchor", "step_x", "step_y"]:
		if iso[k] == Vector2.INF:
			return false
	return true


## An [r, g, b] array of 0-255 values as a Color; transparent for anything else.
static func _color(v) -> Color:
	if typeof(v) != TYPE_ARRAY or v.size() != 3:
		return Color(0, 0, 0, 0)
	return Color8(int(v[0]), int(v[1]), int(v[2]))


## The imported texture as it is (an image file without an import, read
## and uploaded), plus the mask from its pixels, which are then let go.
func _load_texture(path: String) -> bool:
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			var img := tex.get_image()
			if img != null:
				texture = tex
				_take(img)
				return true
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			texture = ImageTexture.create_from_image(img)
			_take(img)
			return true
	return false


func _take(img: Image) -> void:
	size = img.get_size()
	if img.is_compressed():
		img.decompress()
	mask = BitMap.new()
	mask.create_from_image_alpha(img, OPAQUE - 0.002)


## True when the atlas pixel at p is drawn (see mask).
func opaque_at(p: Vector2i) -> bool:
	return mask != null and p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y \
			and mask.get_bitv(p)


func _build_fallback(glyph_table: Dictionary) -> void:
	var cats: PackedInt32Array = glyph_table.get("category", PackedInt32Array())
	var cols: PackedInt32Array = glyph_table.get("color", PackedInt32Array())
	var count := maxi(cats.size(), 1)
	tile_size = 16
	cell_size = Vector2i(tile_size, tile_size)
	columns = 64
	var rows := int(ceil(float(count) / columns))
	var image := Image.create_empty(columns * tile_size, rows * tile_size, false,
			Image.FORMAT_RGBA8)
	cells.resize(count)
	for g in count:
		cells[g] = g
		var c := Color(0, 0, 0, 0)
		if g < cats.size() and cats[g] != NhConst.Category.UNEXPLORED \
				and cats[g] != NhConst.Category.NOTHING:
			c = NhConst.color_of(cols[g] if g < cols.size() else 7)
		var r := Rect2i((g % columns) * tile_size + 2, (g / columns) * tile_size + 2,
				tile_size - 4, tile_size - 4)
		image.fill_rect(r, c)
	texture = ImageTexture.create_from_image(image)
	_take(image)
	source = "fallback"


## Flat diamonds in each glyph's colour, laid out like a generated isometric
## atlas (2:1 diamond in the lower half of a square cell).
func _build_iso_fallback(glyph_table: Dictionary) -> void:
	var cats: PackedInt32Array = glyph_table.get("category", PackedInt32Array())
	var cols: PackedInt32Array = glyph_table.get("color", PackedInt32Array())
	var count := maxi(cats.size(), 1)
	var w := 32
	tile_size = w
	cell_size = Vector2i(w, w)
	columns = 64
	iso = {
		"footprint_size": Vector2(w, w / 2.0), "footprint_origin": Vector2(0, w / 2.0),
		"anchor": Vector2(w / 2.0, w * 0.75), "step_x": Vector2(w / 2.0, w / 4.0),
		"step_y": Vector2(-w / 2.0, w / 4.0), "wall_height": 0.0, "draw_order": "x+y",
	}
	var rows := int(ceil(float(count) / columns))
	var image := Image.create_empty(columns * w, rows * w, false, Image.FORMAT_RGBA8)
	cells.resize(count)
	var a: Vector2 = iso.anchor
	var half: Vector2 = iso.footprint_size * 0.5
	for g in count:
		cells[g] = g
		if g >= cats.size() or cats[g] == NhConst.Category.UNEXPLORED \
				or cats[g] == NhConst.Category.NOTHING:
			continue
		var c := NhConst.color_of(cols[g] if g < cols.size() else 7)
		var o := Vector2i((g % columns) * w, (g / columns) * w)
		for y in range(w / 2, w):
			for x in w:
				if absf(x + 0.5 - a.x) / half.x + absf(y + 0.5 - a.y) / half.y <= 0.9:
					image.set_pixel(o.x + x, o.y + y, c)
	texture = ImageTexture.create_from_image(image)
	_take(image)
	source = "isometric-fallback"


func cell_of(glyph: int) -> int:
	return cells[glyph] if glyph >= 0 and glyph < cells.size() else -1


func atlas_coords(glyph: int) -> Vector2i:
	var c := cell_of(glyph)
	return Vector2i(-1, -1) if c < 0 else Vector2i(c % columns, c / columns)


func region(glyph: int) -> Rect2:
	var a := atlas_coords(glyph)
	return Rect2(Vector2(a * cell_size), Vector2(cell_size))


func grid_size() -> Vector2i:
	return Vector2i(columns, size.y / cell_size.y)
