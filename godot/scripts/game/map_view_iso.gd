extends Node2D
## Isometric renderer over the same GameModel as the 2D and 3D views.
##
## Draws one sprite of the isometric atlas per map cell (the sprite already
## holds the floor under a creature or item), placed and ordered by the
## projection fields of the atlas's glyph map: cell (x, y) has its ground
## centre at x * step_x + y * step_y and its sprite's anchor there, and cells
## are drawn by increasing x + y, so a wall or creature nearer the viewer
## covers what stands behind it.  Raised terrain (walls, doors, trees) just in
## front of the hero is drawn see-through so the hero is never hidden.
##
## Creatures, pets and the hero breathe, and floating ones hover, while
## `animate` is on (Options > Animations): the part of their sprite above the
## floor diamond's back corner is stretched upward by a few pixels on a slow
## wave, each cell at its own phase.  Only this view does it, from the
## sprites every isometric set already has; no frames are added.
##
## Clicks pick the cell whose drawn pixel is under the mouse, front to back,
## so the top of a raised wall picks the wall and not the floor behind it;
## where nothing is drawn, the diamond under the mouse.  Left = step/travel,
## right = inspect, through `clicked` like the other views.

signal clicked(cell: Vector2i, button: int)
## Emitted once, on the core's first map draw.
signal first_drawn

const NhConst = preload("res://scripts/core/nh_const.gd")
## Remembered-but-not-visible cells.
const DIM := Color(0.5, 0.5, 0.62)
## Alpha of raised terrain in front of the hero.
const SEE_THROUGH := 0.35
## Half the side of the backdrop square drawn in the atlas's background colour.
const BACKDROP := 200000.0
## The step across the screen of a 64 px isometric cell.  A set with larger
## cells is drawn scaled down to it, so every set opens at the same map scale.
const REFERENCE_STEP := 32.0
## The player's zoom range, on top of that scale: out far enough to see a
## whole level in a small window.
const MIN_ZOOM := 0.25
const MAX_ZOOM := 3.0
## Idle motion: redraws a second while a creature is in view, and the
## period (seconds) and height (pixels of a 64 px cell) of each wave.
const ANIM_FPS := 15.0
const BREATH_PERIOD := 2.8
const BREATH_PX := 1.5
const HOVER_PERIOD := 1.8
const HOVER_PX := 3.5
## Monster classes that float or fly and so hover rather than breathe.
const HOVERING := ["S_EYE", "S_LIGHT", "S_VORTEX", "S_BAT", "S_GHOST"]
enum Idle { NONE, BREATHE, HOVER }

var model
var atlas
var glyph_table := {}
var _drawn := false
var _camera: Camera2D
var _view_offset := Vector2.ZERO
var _zoom := 1.0
## glyph of the room floor drawn under a see-through cell; -2 until looked up
var _floor_glyph := -2
var _order: Array[Vector2i] = []
## atlas cell -> true when its sprite rises above its floor diamond
var _raised := {}
## Options > Animations.
var animate := true:
	set(on):
		animate = on
		queue_redraw()
## Seconds of idle motion so far, and since the last idle redraw.
var anim_time := 0.0
var _anim_wait := 0.0
## Cells drawn with idle motion in the last draw: none means no redraws.
var animated_cells := 0
## glyph -> Idle, from the glyph table
var _idle := {}


func setup(p_model, p_atlas, p_glyph_table: Dictionary) -> void:
	model = p_model
	glyph_table = p_glyph_table
	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	add_child(_camera)
	set_atlas(p_atlas)
	model.cell_changed.connect(_on_cell)
	model.map_cleared.connect(redraw)
	model.vision_changed.connect(queue_redraw)
	model.hero_moved.connect(func(_x, _y):
		_center()
		queue_redraw())


func set_atlas(p_atlas) -> void:
	atlas = p_atlas
	_raised.clear()
	# a set drawn scaled down is filtered so its detail averages, not drops out
	texture_filter = (TEXTURE_FILTER_LINEAR if _scale() < 1.0
			else TEXTURE_FILTER_PARENT_NODE)
	if _camera != null:
		_apply_zoom()
	redraw()
	# another set can step across the screen at another size
	if model != null and _camera != null and _camera.is_inside_tree():
		_center(true)


## The core's glyph table, once a game has started.
func set_glyph_table(p_glyph_table: Dictionary) -> void:
	glyph_table = p_glyph_table
	_raised.clear()
	_idle.clear()
	_floor_glyph = -2
	queue_redraw()


func activate(on: bool) -> void:
	visible = on
	_camera.enabled = on
	if on:
		_camera.make_current()
		_center(true)


func is_active() -> bool:
	return visible and _camera.enabled


func camera() -> Camera2D:
	return _camera


## True once the core has drawn at least one map cell.
func has_drawn() -> bool:
	return _drawn


func redraw() -> void:
	_order = draw_order(model.width, model.height)
	queue_redraw()


func _on_cell(x: int, y: int) -> void:
	queue_redraw()
	if not _drawn and atlas.cell_of(model.glyph_at(x, y)) >= 0:
		_drawn = true
		_on_first_draw()


## The core's first map draw: show the map and centre on the hero right away.
func _on_first_draw() -> void:
	if _camera.enabled:
		_camera.make_current()
	_center(true)
	first_drawn.emit()


# --- projection (static, shared with the tests) ---------------------------

## Screen position of a cell's ground centre (the anchor of its sprite).
static func ground_point(cell: Vector2, iso: Dictionary) -> Vector2:
	return cell.x * iso.step_x + cell.y * iso.step_y


## The inverse of ground_point: fractional map coordinates of a screen point.
static func ground_coords(p: Vector2, iso: Dictionary) -> Vector2:
	return Transform2D(iso.step_x, iso.step_y, Vector2.ZERO).affine_inverse() * p


## The cell whose floor diamond contains a screen point.
static func ground_cell(p: Vector2, iso: Dictionary) -> Vector2i:
	var u := ground_coords(p, iso)
	return Vector2i(floori(u.x + 0.5), floori(u.y + 0.5))


## Top-left corner of a cell's sprite on screen.
static func sprite_origin(cell: Vector2i, iso: Dictionary) -> Vector2:
	return ground_point(Vector2(cell), iso) - iso.anchor


## Every cell of a w x h map, back to front: by x + y, then by x.
static func draw_order(w: int, h: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s in w + h - 1:
		for x in range(maxi(0, s - h + 1), mini(w - 1, s) + 1):
			out.append(Vector2i(x, s - x))
	return out


## Drawn later = nearer the viewer.
static func in_front(a: Vector2i, b: Vector2i) -> bool:
	return a.x + a.y > b.x + b.y or (a.x + a.y == b.x + b.y and a.x > b.x)


## The cell under a screen point: of the cells whose sprite covers it, the
## frontmost for which `opaque.call(cell, point_in_sprite)` is true, else the
## cell whose floor diamond holds the point.
static func pick(p: Vector2, iso: Dictionary, cell_size: Vector2, opaque: Callable) -> Vector2i:
	# a sprite covers p when its ground point lies in [p + anchor - cell_size, p + anchor]
	var lo: Vector2 = p + iso.anchor - cell_size
	var hi: Vector2 = p + iso.anchor
	var box := Rect2(lo, hi - lo)
	var corners := [ground_coords(lo, iso), ground_coords(hi, iso),
			ground_coords(Vector2(lo.x, hi.y), iso), ground_coords(Vector2(hi.x, lo.y), iso)]
	var mn: Vector2 = corners[0]
	var mx: Vector2 = corners[0]
	for c in corners:
		mn = mn.min(c)
		mx = mx.max(c)
	var cands: Array[Vector2i] = []
	for y in range(floori(mn.y), ceili(mx.y) + 1):
		for x in range(floori(mn.x), ceili(mx.x) + 1):
			var gp := ground_point(Vector2(x, y), iso)
			if gp.x >= box.position.x and gp.y >= box.position.y \
					and gp.x < box.end.x and gp.y < box.end.y:
				cands.append(Vector2i(x, y))
	cands.sort_custom(in_front)
	for c in cands:
		if opaque.call(c, p - sprite_origin(c, iso)):
			return c
	return ground_cell(p, iso)


## True for a cell drawn see-through: raised terrain whose sprite can cover
## the hero standing at `hero` (just in front of it).
static func covers_hero(hero: Vector2i, cell: Vector2i) -> bool:
	var d := cell - hero
	return hero.x >= 0 and d != Vector2i.ZERO and d.x >= 0 and d.y >= 0 \
		and d.x <= 2 and d.y <= 2


## How far (pixels of a 64 px cell) the top of a creature's sprite is
## raised at time t: a smooth wave from 0 to the class's height, its phase
## taken from the cell so neighbours do not move together.
static func idle_lift(kind: int, t: float, cell: Vector2i) -> float:
	if kind == Idle.NONE:
		return 0.0
	var period := HOVER_PERIOD if kind == Idle.HOVER else BREATH_PERIOD
	var height := HOVER_PX if kind == Idle.HOVER else BREATH_PX
	var phase := cell_phase(cell)
	return height * (0.5 - 0.5 * cos(TAU * (t / period + phase)))


## A fixed pseudo-random phase in [0, 1) for a map cell.
static func cell_phase(cell: Vector2i) -> float:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663)
	return float(posmod(h, 997)) / 997.0


## Idle kind of glyph g: creatures (also pets, detected and ridden ones, and
## the hero, who is drawn with a creature glyph) breathe or hover.
func idle_kind(g: int) -> int:
	if _idle.has(g):
		return _idle[g]
	var kind := Idle.NONE
	var cats: PackedInt32Array = glyph_table.get("category", PackedInt32Array())
	var syms: PackedStringArray = glyph_table.get("symname", PackedStringArray())
	if g >= 0 and g < cats.size() and cats[g] in [NhConst.Category.MONSTER,
			NhConst.Category.PET, NhConst.Category.DETECTED, NhConst.Category.RIDDEN]:
		kind = Idle.HOVER if g < syms.size() and syms[g] in HOVERING else Idle.BREATHE
	_idle[g] = kind
	return kind


func _process(delta: float) -> void:
	if not visible or not animate or animated_cells == 0:
		return
	anim_time += delta
	_anim_wait += delta
	if _anim_wait >= 1.0 / ANIM_FPS:
		_anim_wait = 0.0
		queue_redraw()


# --- drawing --------------------------------------------------------------

func _draw() -> void:
	if atlas == null or atlas.iso.is_empty():
		return
	var tex: Texture2D = atlas.texture
	var size := Vector2(atlas.cell_size)
	var bg: Color = atlas.iso.get("background", Color(0, 0, 0, 0))
	if bg.a > 0:
		# far past any map and any zoom, so panning never shows its edge
		draw_rect(Rect2(-BACKDROP, -BACKDROP, 2 * BACKDROP, 2 * BACKDROP), bg)
	# the idle stretch: above `split` in a cell, in that cell's pixels
	var split: float = atlas.iso.footprint_origin.y
	var px_scale: float = size.y / 64.0
	var whole_px := texture_filter != TEXTURE_FILTER_LINEAR
	var moving := 0
	for c in _order:
		var g: int = model.glyph_at(c.x, c.y)
		if atlas.cell_of(g) < 0:
			continue
		var mod := Color.WHITE
		if not model.is_visible(c.x, c.y):
			mod = DIM
		var rect := Rect2(sprite_origin(c, atlas.iso), size)
		if _see_through(c, g):
			# the floor first, so the backdrop does not show through it
			var floor_glyph := _floor_under()
			if floor_glyph >= 0:
				draw_texture_rect_region(tex, rect, atlas.region(floor_glyph),
						Color(mod.r, mod.g, mod.b))
			mod.a = SEE_THROUGH
		var kind: int = idle_kind(g) if animate and mod == Color.WHITE else Idle.NONE
		if kind == Idle.NONE:
			draw_texture_rect_region(tex, rect, atlas.region(g), mod)
			continue
		moving += 1
		var lift: float = idle_lift(kind, anim_time, c) * px_scale
		if whole_px:
			lift = roundf(lift)
		var src: Rect2 = atlas.region(g)
		var cut := split
		var src_cut := split * src.size.y / size.y
		# the feet (and any floor baked into the tile) stay; the rest stretches up
		draw_texture_rect_region(tex,
				Rect2(rect.position + Vector2(0, cut), Vector2(size.x, size.y - cut)),
				Rect2(src.position + Vector2(0, src_cut), Vector2(src.size.x, src.size.y - src_cut)),
				mod)
		draw_texture_rect_region(tex,
				Rect2(rect.position - Vector2(0, lift), Vector2(size.x, cut + lift)),
				Rect2(src.position, Vector2(src.size.x, src_cut)), mod)
	animated_cells = moving


## The room floor's glyph, or -1 without a glyph table that names it.
func _floor_under() -> int:
	if _floor_glyph == -2:
		_floor_glyph = -1
		var names: PackedStringArray = glyph_table.get("symname", PackedStringArray())
		var cats: PackedInt32Array = glyph_table.get("category", PackedInt32Array())
		for i in mini(names.size(), cats.size()):
			if names[i] == "S_room" and cats[i] == NhConst.Category.CMAP \
					and atlas.cell_of(i) >= 0:
				_floor_glyph = i
				break
	return _floor_glyph


func _see_through(c: Vector2i, g: int) -> bool:
	return covers_hero(model.hero, c) and _is_raised_terrain(g)


## Terrain (not a creature or item) whose sprite rises above its floor.
func _is_raised_terrain(g: int) -> bool:
	var cats: PackedInt32Array = glyph_table.get("category", PackedInt32Array())
	if g < cats.size() and cats[g] != NhConst.Category.CMAP:
		return false
	var cell: int = atlas.cell_of(g)
	if cell < 0:
		return false
	if not _raised.has(cell):
		_raised[cell] = _rises(g)
	return _raised[cell]


## Any drawn pixel at least half a wall above the floor diamond's top corner.
func _rises(g: int) -> bool:
	var r: Rect2 = atlas.region(g)
	var top := int(atlas.iso.footprint_origin.y - maxf(atlas.iso.wall_height, 2.0) * 0.5)
	for y in maxi(top, 0):
		for x in int(r.size.x):
			if atlas.opaque_at(Vector2i(int(r.position.x) + x, int(r.position.y) + y)):
				return true
	return false


## True when the sprite drawn at `cell` has a visible pixel at `local`.
func is_opaque(cell: Vector2i, local: Vector2) -> bool:
	if not model.in_bounds(cell.x, cell.y):
		return false
	var g: int = model.glyph_at(cell.x, cell.y)
	if atlas.cell_of(g) < 0 or _see_through(cell, g):
		return false
	var p := Vector2i(local.floor())
	if p.x < 0 or p.y < 0 or p.x >= atlas.cell_size.x or p.y >= atlas.cell_size.y:
		return false
	var r: Rect2 = atlas.region(g)
	return atlas.opaque_at(Vector2i(int(r.position.x) + p.x, int(r.position.y) + p.y))


## The map cell under a point in this node's coordinates.
func cell_at(local: Vector2) -> Vector2i:
	return pick(local, atlas.iso, Vector2(atlas.cell_size), is_opaque)


# --- camera and input -----------------------------------------------------

## Centre the camera on the hero (or the cursor; the middle of the map until
## the core has placed either).  `snap` skips the smoothing pan.
func _center(snap := false) -> void:
	var c: Vector2i = model.hero if model.hero.x >= 0 else model.cursor
	var p := Vector2(model.width - 1, model.height - 1) * 0.5
	if c.x >= 0 and not _level_fits():
		p = Vector2(c)
	_camera.position = ground_point(p, atlas.iso)
	if snap and _camera.is_inside_tree():
		_camera.reset_smoothing()


func zoom_by(f: float) -> void:
	_zoom = clampf(_zoom * f, MIN_ZOOM, MAX_ZOOM)
	_apply_zoom()
	if model != null:
		_center()


## True when the whole level, at this zoom, fits in the screen with room to
## spare: the view then holds the level still in the middle.
func _level_fits() -> bool:
	if atlas == null or atlas.iso.is_empty() or not is_inside_tree():
		return false
	var span: Vector2 = (absf(atlas.iso.step_x.x) + absf(atlas.iso.step_y.x)) \
			* Vector2(1, 0) * (model.width + model.height) * 0.5
	span.y = (absf(atlas.iso.step_x.y) + absf(atlas.iso.step_y.y)) \
			* (model.width + model.height) * 0.5 + atlas.iso.wall_height
	var shown: Vector2 = span * _camera.zoom.x
	var room: Vector2 = get_viewport_rect().size * 0.75
	return shown.x <= room.x and shown.y <= room.y


## The player's zoom; 1 is the scale every set opens at.
func zoom_level() -> float:
	return _zoom


## How much this set is scaled to step across the screen as a 64 px cell does.
func _scale() -> float:
	if atlas == null or atlas.iso.is_empty() or atlas.iso.step_x.x <= 0.0:
		return 1.0
	return REFERENCE_STEP / atlas.iso.step_x.x


func _apply_zoom() -> void:
	_camera.zoom = Vector2.ONE * _zoom * _scale()
	_apply_view_offset()


## Show the hero `px` screen pixels from the viewport's centre: the middle of
## the part of the screen the HUD leaves for the map (game_root.gd).
func set_view_offset(px: Vector2) -> void:
	_view_offset = px
	_apply_view_offset()


func _apply_view_offset() -> void:
	# Camera2D.offset is in world units, so it scales with the zoom
	_camera.offset = -_view_offset / _camera.zoom


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				zoom_by(1.1)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom_by(1.0 / 1.1)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				var cell := cell_at(make_canvas_position_local(event.position))
				if model.in_bounds(cell.x, cell.y):
					clicked.emit(cell, event.button_index)
					get_viewport().set_input_as_handled()
