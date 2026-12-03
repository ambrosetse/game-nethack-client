extends RefCounted
## The on-screen direction picker: eight compass buttons around "here" ('.'),
## with up '<' and down '>' below, each sending the key the keyboard would
## for that direction in the current movement scheme (vi-keys or number pad).

## Direction -> [vi-key, numpad digit] (input_mapper.gd uses this table too)
const DIRS := {
	"w": ["h", "4"], "e": ["l", "6"], "n": ["k", "8"], "s": ["j", "2"],
	"nw": ["y", "7"], "ne": ["u", "9"], "sw": ["b", "1"], "se": ["n", "3"],
}

## [id, arrow] in grid order
const GRID := [
	["nw", "↖"], ["n", "↑"], ["ne", "↗"],
	["w", "←"], ["self", "·"], ["e", "→"],
	["sw", "↙"], ["s", "↓"], ["se", "↘"],
]
const ARROWS := "↖↑↗←·→↙↓↘"


## Key code for direction `id` (a compass point, "self", "up" or "down").
static func key_for(id: String, number_pad: bool) -> int:
	match id:
		"self":
			return ".".unicode_at(0)
		"up":
			return "<".unicode_at(0)
		"down":
			return ">".unicode_at(0)
	if DIRS.has(id):
		return String(DIRS[id][1 if number_pad else 0]).unicode_at(0)
	return -1


## Builds the pad; `on_key` is called with the key code of the button pressed.
## Buttons never take keyboard focus, so typed keys still reach the game.
static func build(number_pad: bool, on_key: Callable, with_stairs := true) -> Control:
	var box := VBoxContainer.new()
	box.name = "DirectionPad"
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for g in GRID:
		var b := _button(g[1], "DIR_" + String(g[0]).to_upper())
		b.name = "Dir_" + g[0]
		b.pressed.connect(on_key.bind(key_for(g[0], number_pad)))
		grid.add_child(b)
	if with_stairs:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(row)
		for s in [["up", "<", "DIR_UP"], ["down", ">", "DIR_DOWN"]]:
			var b := _button(s[1], s[2])
			b.name = "Dir_" + s[0]
			b.custom_minimum_size = Vector2(70, 40)
			b.pressed.connect(on_key.bind(key_for(s[0], number_pad)))
			row.add_child(b)
	return box


static func _button(text: String, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(48, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	return b
