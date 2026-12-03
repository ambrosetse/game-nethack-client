extends Control
## Mouse controls over the map, the same in the 2D, isometric and 3D views:
##
## * the action bar along the bottom (above the status panel, clear of the
##   map's centre): a button per common command, each sending the key the
##   keyboard would, through InputMapper.press_command;
## * the frontend buttons beside the message log's History button: help,
##   view, 3D camera, inventory panel and the in-game menu (F1-F4, Esc);
## * the "All commands" panel: every command in the engine's command table
##   by category, each clickable, with a count to put before the next one;
## * the prompt bar under the message log, shown while the core waits for a
##   key outside the command prompt: picking a map position (Pick / Cancel),
##   a direction read as a key (the direction pad), or any key (Continue /
##   Cancel).
## Y/n questions, getdir, menus and text entry are answered in dialogs.gd.

const Commands = preload("res://scripts/ui/commands.gd")
const DirectionPad = preload("res://scripts/ui/direction_pad.gd")

var mapper
var hud
## frontend action id ("@help", ...) -> Callable
var actions := {}

var _table: Array = []
var _bar: PanelContainer
## action bar id -> Button
var _bar_buttons := {}
## frontend id -> Button
var _frontend_buttons := {}
var _panel: PanelContainer
## command name -> Button in the panel
var _panel_buttons := {}
var _count_spin: SpinBox
var _prompt: PanelContainer
var _prompt_box: HBoxContainer
var _prompt_kind := ""


func setup(p_mapper, p_hud, p_actions: Dictionary) -> void:
	mapper = p_mapper
	hud = p_hud
	actions = p_actions
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_table = Session.command_list()
	_build_bar()
	_build_frontend()
	_build_panel()
	_build_prompt()
	if hud.has_signal("item_action"):
		hud.item_action.connect(run_item_command)


## The engine's command table the controls were built from.
func command_table() -> Array:
	return _table


func panel_open() -> bool:
	return _panel.visible


# --- sending ----------------------------------------------------------------

## Send command `name` (a row of the engine's table), with the count from the
## panel in front of it.  Returns whether it was sent.
func run_command(name: String) -> bool:
	var spec := Commands.action_spec(_table, name)
	return _send(spec, "")


## Send command `name` for inventory item `letter` (the inventory menu).
func run_item_command(name: String, letter: String) -> bool:
	return _send(Commands.action_spec(_table, name), letter)


func _send(spec: Dictionary, item: String) -> bool:
	var prefix := Commands.count_keys(int(_count_spin.value), _number_pad())
	if mapper.press_command(spec, prefix, item):
		_count_spin.value = 0
		return true
	return false


func _number_pad() -> bool:
	return Session.model.number_pad if Session.model else false


## A button of the action bar or the frontend strip, by id.
func press(id: String) -> void:
	if id == "@commands":
		open_panel()
	elif id.begins_with("@"):
		if actions.has(id):
			actions[id].call()
	else:
		run_command(id)


# --- action bar -------------------------------------------------------------

func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.name = "ActionBar"
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 8
	_bar.offset_right = -268
	_bar.offset_top = -120
	_bar.offset_bottom = -120
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.self_modulate = Color(1, 1, 1, 0.85)
	add_child(_bar)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_bar.add_child(flow)
	for a in Commands.ACTION_BAR:
		var b := _icon_button(a[2], Color(a[3]), a[1])
		b.name = "Act_" + String(a[0]).trim_prefix("@")
		b.pressed.connect(press.bind(a[0]))
		flow.add_child(b)
		_bar_buttons[a[0]] = b


static func _icon_button(icon: String, color: Color, label: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(60, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = label
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(box)
	var i := Label.new()
	i.text = icon
	i.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	i.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	i.add_theme_font_size_override("font_size", 20)
	i.add_theme_color_override("font_color", color)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(i)
	var l := Label.new()
	l.name = "Label"
	l.text = label
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return b


## The bar's top edge on screen: the map is shown above it.
func bar_top() -> float:
	return _bar.get_global_rect().position.y


func action_button(id: String) -> Button:
	return _bar_buttons.get(id)


func frontend_button(id: String) -> Button:
	return _frontend_buttons.get(id)


# --- frontend buttons ---------------------------------------------------------

func _build_frontend() -> void:
	for f in Commands.FRONTEND:
		if f[0] == "@history" and hud.has_method("history_button"):
			# the log's own History button already does F5
			_frontend_buttons[f[0]] = hud.history_button()
			continue
		var b := Button.new()
		b.name = "Fkey_" + String(f[0]).trim_prefix("@")
		b.text = f[1]
		b.tooltip_text = f[2]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(press.bind(f[0]))
		hud.add_header_button(b)
		_frontend_buttons[f[0]] = b


# --- all commands panel -------------------------------------------------------

func _build_panel() -> void:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.name = "CommandPanel"
	_panel.visible = false
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var t := Label.new()
	t.text = "CMD_PANEL_TITLE"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cl := Label.new()
	cl.text = "CMD_COUNT"
	cl.tooltip_text = "CMD_COUNT_HINT"
	cl.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(cl)
	_count_spin = SpinBox.new()
	_count_spin.name = "Count"
	_count_spin.min_value = 0
	_count_spin.max_value = 9999
	_count_spin.custom_minimum_size = Vector2(100, 0)
	_count_spin.tooltip_text = "CMD_COUNT_HINT"
	head.add_child(_count_spin)
	for n in [5, 10, 20, 100]:
		var nb := Button.new()
		nb.text = str(n)
		nb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nb.focus_mode = Control.FOCUS_NONE
		nb.pressed.connect(func(): _count_spin.value = n)
		head.add_child(nb)
	var clear := Button.new()
	clear.text = "CMD_COUNT_CLEAR"
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(func(): _count_spin.value = 0)
	head.add_child(clear)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(820, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var entries := Commands.panel_entries(_table)
	for cat in Commands.CATEGORY_ORDER:
		var cmds: Array = entries[cat]
		if cmds.is_empty():
			continue
		var h := Label.new()
		h.text = cat
		h.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
		list.add_child(h)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(grid)
		for cmd in cmds:
			var b := Button.new()
			b.name = "Cmd_" + _node_name(cmd.name)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(400, 0)
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_panel_pick.bind(cmd.name))
			grid.add_child(b)
			_panel_buttons[cmd.name] = b
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(foot)
	var close := Button.new()
	close.text = "UI_CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	foot.add_child(close)


static func _node_name(cmd_name: String) -> String:
	match cmd_name:
		"#":
			return "extcmd"
		"?":
			return "extlist"
	return cmd_name


## The panel's text for a command: its key (or #name), name and description,
## the description through the core-text catalogue.
static func entry_text(cmd: Dictionary) -> String:
	var spec := Commands.send_spec(cmd)
	var key := Commands.key_label(int(spec.key)) if spec.has("key") else "#" + String(cmd.name)
	var desc: String = Session.core_text(cmd.get("desc", ""))
	if spec.has("key"):
		return "%s   %s - %s" % [key, cmd.name, desc]
	return "%s - %s" % [key, desc]


func open_panel() -> void:
	for cmd in _table:
		if _panel_buttons.has(cmd.name):
			_panel_buttons[cmd.name].text = entry_text(cmd)
			_panel_buttons[cmd.name].tooltip_text = Session.core_text(cmd.get("desc", ""))
	_panel.visible = true


func close_panel() -> void:
	_panel.visible = false


func _panel_pick(name: String) -> void:
	close_panel()
	run_command(name)


## The panel's button for command `name` (tests).
func panel_button(name: String) -> Button:
	return _panel_buttons.get(name)


# --- prompt bar ---------------------------------------------------------------

func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.name = "PromptBar"
	_prompt.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_prompt.offset_left = 8
	_prompt.offset_right = -268
	_prompt.offset_top = 112
	_prompt.offset_bottom = 112
	_prompt.visible = false
	add_child(_prompt)
	var center := CenterContainer.new()
	_prompt.add_child(center)
	_prompt_box = HBoxContainer.new()
	_prompt_box.add_theme_constant_override("separation", 10)
	center.add_child(_prompt_box)


func _process(_delta: float) -> void:
	var kind := Session.key_prompt()
	if kind == "command":
		kind = ""
	if kind != _prompt_kind:
		_show_prompt(kind)


func prompt_kind() -> String:
	return _prompt_kind


func _show_prompt(kind: String) -> void:
	_prompt_kind = kind
	for c in _prompt_box.get_children():
		_prompt_box.remove_child(c)
		c.queue_free()
	_prompt.visible = kind != ""
	match kind:
		"getpos":
			_prompt_label("PROMPT_GETPOS")
			_prompt_button("PROMPT_PICK", [".".unicode_at(0)])
			_prompt_button("UI_CANCEL", [27])
		"direction":
			_prompt_label("PROMPT_DIRECTION")
			_prompt_box.add_child(DirectionPad.build(_number_pad(), func(k): mapper.press_keys([k])))
			_prompt_button("UI_CANCEL", [27])
		"key":
			_prompt_label("PROMPT_KEY")
			_prompt_button("PROMPT_CONTINUE", [32])
			_prompt_button("UI_CANCEL", [27])


func _prompt_label(key: String) -> void:
	var l := Label.new()
	l.text = key
	_prompt_box.add_child(l)


func _prompt_button(key: String, keys: Array) -> void:
	var b := Button.new()
	b.name = "Prompt_" + key
	b.text = key
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): mapper.press_keys(keys))
	_prompt_box.add_child(b)


## The prompt bar's buttons (tests).
func prompt_buttons() -> Array:
	return _prompt_box.find_children("*", "Button", true, false)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and k.keycode == KEY_ESCAPE and _panel.visible:
		close_panel()
		get_viewport().set_input_as_handled()
