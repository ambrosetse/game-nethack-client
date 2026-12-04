extends PanelContainer
## Options panel, used from the main menu and in-game (Esc menu / F10).
##
## Every change goes straight to Settings, which persists it and emits
## `changed`; the game scene reacts (renderer swap, tileset reload).

signal closed

const Credits = preload("res://scripts/ui/credits.gd")

## Tileset option order; matches the items added in _ready().
const TILESETS := ["illustrated", "original", "classic"]

var _lang: OptionButton
var _renderer: OptionButton
var _input: OptionButton
var _tiles: OptionButton
var _iso_tiles: OptionButton
var _animations: CheckButton


func _ready() -> void:
	custom_minimum_size = Vector2(460, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "OPTIONS_TITLE"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	box.add_child(grid)

	_lang = _row(grid, "OPTIONS_LANGUAGE")
	for code in Settings.LOCALES:
		_lang.add_item(Settings.LOCALE_NAMES[code])
	_lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_lang.select(Settings.LOCALES.find(Settings.language))
	_lang.item_selected.connect(func(i): Settings.set_value("language", Settings.LOCALES[i]))

	_renderer = _row(grid, "OPTIONS_RENDERER")
	# one item per Settings.RENDERERS entry, in that order
	_renderer.add_item("OPTIONS_RENDERER_2D")
	_renderer.add_item("OPTIONS_RENDERER_ISO")
	_renderer.add_item("OPTIONS_RENDERER_3D")
	_renderer.select(_renderer_index())
	_renderer.item_selected.connect(func(i): Settings.set_value("renderer", Settings.RENDERERS[i]))

	_input = _row(grid, "OPTIONS_MOVEMENT")
	_input.add_item("OPTIONS_MOVEMENT_VI")
	_input.add_item("OPTIONS_MOVEMENT_NUMPAD")
	_input.select(1 if Settings.number_pad else 0)
	_input.item_selected.connect(func(i): Settings.set_value("number_pad", i == 1))

	_tiles = _row(grid, "OPTIONS_TILESET")
	_tiles.add_item("OPTIONS_TILESET_ILLUSTRATED")
	_tiles.add_item("OPTIONS_TILESET_ORIGINAL")
	_tiles.add_item("OPTIONS_TILESET_CLASSIC")
	_tiles.select(_tileset_index())
	_tiles.item_selected.connect(func(i): Settings.set_value("tileset", TILESETS[i]))

	_iso_tiles = _row(grid, "OPTIONS_ISO_TILESET")
	# one item per Settings.ISO_TILESETS entry, in that order
	_iso_tiles.add_item("OPTIONS_ISO_TILESET_DUNGEON")
	_iso_tiles.add_item("OPTIONS_ISO_TILESET_GOTHIC")
	_iso_tiles.add_item("OPTIONS_ISO_TILESET_BRIGHT")
	_iso_tiles.select(_iso_tileset_index())
	_iso_tiles.item_selected.connect(
			func(i): Settings.set_value("iso_tileset", Settings.ISO_TILESETS[i]))

	_animations = CheckButton.new()
	_animations.text = "OPTIONS_ANIMATIONS"
	_animations.button_pressed = Settings.animations
	_animations.toggled.connect(func(on): Settings.set_value("animations", on))
	box.add_child(_animations)

	var hint := Label.new()
	hint.text = "OPTIONS_HINT"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)

	var credits := Button.new()
	credits.text = "OPTIONS_CREDITS"
	credits.pressed.connect(_show_credits)
	box.add_child(credits)

	var close := Button.new()
	close.text = "UI_CLOSE"
	close.pressed.connect(func(): closed.emit())
	box.add_child(close)
	Settings.changed.connect(_on_settings_changed)


func _show_credits() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "OPTIONS_CREDITS"
	var label := Label.new()
	label.text = Credits.text()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(520, 0)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dlg.add_child(label)
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered()


func _renderer_index() -> int:
	return maxi(Settings.RENDERERS.find(Settings.renderer), 0)


func _tileset_index() -> int:
	return maxi(TILESETS.find(Settings.tileset), 0)


func _iso_tileset_index() -> int:
	return maxi(Settings.ISO_TILESETS.find(Settings.iso_tileset), 0)


func _row(grid: GridContainer, key: String) -> OptionButton:
	var l := Label.new()
	l.text = key
	grid.add_child(l)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(o)
	return o


## Keep the widgets in sync when a hotkey changes a setting elsewhere.
func _on_settings_changed(key: String) -> void:
	match key:
		"renderer":
			_renderer.select(_renderer_index())
		"tileset":
			_tiles.select(_tileset_index())
		"iso_tileset":
			_iso_tiles.select(_iso_tileset_index())
		"animations":
			_animations.set_pressed_no_signal(Settings.animations)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and event is InputEventKey \
			and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
