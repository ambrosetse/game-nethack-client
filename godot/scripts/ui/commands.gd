extends RefCounted
## The commands the mouse can give: the action bar's buttons, the "All
## commands" panel's categories, and how each is sent to the core.
##
## The panel lists the core's own command table (Session.command_list(), the
## engine's extcmdlist), so a command the engine adds still appears - under
## CAT_OTHER until it is given a category here.  A command with a plain or
## Ctrl key is sent as that key; one without (or with only a Meta key) as '#'
## and its name, exactly as typed at the extended-command prompt.

## func_tab.h command flags
const F_WIZMODE := 0x0004
const F_NOT_AVAILABLE := 0x0010
const F_INTERNAL := 0x0040
const F_PREFIX := 0x0200
const F_MOVEMENT := 0x0400

const CAT_MOVE := "CMD_CAT_MOVE"
const CAT_ACT := "CMD_CAT_ACT"
const CAT_ITEMS := "CMD_CAT_ITEMS"
const CAT_WEAR := "CMD_CAT_WEAR"
const CAT_INFO := "CMD_CAT_INFO"
const CAT_GAME := "CMD_CAT_GAME"
const CAT_OTHER := "CMD_CAT_OTHER"
const CATEGORY_ORDER := [CAT_MOVE, CAT_ACT, CAT_ITEMS, CAT_WEAR, CAT_INFO, CAT_GAME, CAT_OTHER]

## Category of every command in the engine's table, by name.  Movement rows
## (move*, run*, rush*) are matched by their flag instead.
const CATEGORY := {
	"travel": CAT_MOVE, "retravel": CAT_MOVE, "up": CAT_MOVE, "down": CAT_MOVE,
	"jump": CAT_MOVE, "ride": CAT_MOVE, "run": CAT_MOVE, "rush": CAT_MOVE,
	"fight": CAT_MOVE, "reqmenu": CAT_MOVE, "teleport": CAT_MOVE,
	"search": CAT_ACT, "wait": CAT_ACT, "open": CAT_ACT, "close": CAT_ACT,
	"kick": CAT_ACT, "force": CAT_ACT, "untrap": CAT_ACT, "loot": CAT_ACT,
	"chat": CAT_ACT, "pay": CAT_ACT, "sit": CAT_ACT, "pray": CAT_ACT,
	"offer": CAT_ACT, "turn": CAT_ACT, "monster": CAT_ACT, "engrave": CAT_ACT,
	"wipe": CAT_ACT, "tip": CAT_ACT, "enhance": CAT_ACT,
	"pickup": CAT_ITEMS, "drop": CAT_ITEMS, "droptype": CAT_ITEMS, "apply": CAT_ITEMS,
	"eat": CAT_ITEMS, "quaff": CAT_ITEMS, "read": CAT_ITEMS, "zap": CAT_ITEMS,
	"cast": CAT_ITEMS, "throw": CAT_ITEMS, "fire": CAT_ITEMS, "quiver": CAT_ITEMS,
	"dip": CAT_ITEMS, "rub": CAT_ITEMS, "invoke": CAT_ITEMS, "adjust": CAT_ITEMS,
	"call": CAT_ITEMS, "name": CAT_ITEMS,
	"wield": CAT_WEAR, "swap": CAT_WEAR, "twoweapon": CAT_WEAR, "wear": CAT_WEAR,
	"takeoff": CAT_WEAR, "takeoffall": CAT_WEAR, "puton": CAT_WEAR, "remove": CAT_WEAR,
	"inventory": CAT_INFO, "inventtype": CAT_INFO, "perminv": CAT_INFO, "look": CAT_INFO,
	"glance": CAT_INFO, "whatis": CAT_INFO, "whatdoes": CAT_INFO, "showtrap": CAT_INFO,
	"terrain": CAT_INFO, "lookaround": CAT_INFO, "herecmdmenu": CAT_INFO,
	"therecmdmenu": CAT_INFO, "seeall": CAT_INFO, "seeamulet": CAT_INFO,
	"seearmor": CAT_INFO, "seerings": CAT_INFO, "seetools": CAT_INFO,
	"seeweapon": CAT_INFO, "showgold": CAT_INFO, "showspells": CAT_INFO,
	"known": CAT_INFO, "knownclass": CAT_INFO, "attributes": CAT_INFO,
	"overview": CAT_INFO, "conduct": CAT_INFO, "chronicle": CAT_INFO,
	"vanquished": CAT_INFO, "genocided": CAT_INFO, "annotate": CAT_INFO,
	"prevmsg": CAT_INFO, "history": CAT_INFO, "version": CAT_INFO,
	"versionshort": CAT_INFO,
	"#": CAT_GAME, "?": CAT_GAME, "help": CAT_GAME, "options": CAT_GAME,
	"optionsfull": CAT_GAME, "saveoptions": CAT_GAME, "autopickup": CAT_GAME,
	"toggle": CAT_GAME, "redraw": CAT_GAME, "repeat": CAT_GAME, "save": CAT_GAME,
	"quit": CAT_GAME, "exploremode": CAT_GAME, "bugreport": CAT_GAME,
	"shell": CAT_GAME, "suspend": CAT_GAME,
}

## The action bar: [id, label, icon text, icon colour].  An id is a command
## name from the engine's table (sent like a panel entry) or a frontend
## action handled by the bar (see FRONTEND).
const ACTION_BAR := [
	["search", "ACT_SEARCH", "s", "c8c8c8"],
	["wait", "ACT_WAIT", ".", "c8c8c8"],
	["pickup", "ACT_PICKUP", ",", "e0c060"],
	["inventory", "ACT_INVENTORY", "i", "e0c060"],
	["look", "ACT_LOOK", ":", "8ab4f8"],
	["apply", "ACT_APPLY", "(", "c09060"],
	["eat", "ACT_EAT", "%", "d09050"],
	["quaff", "ACT_QUAFF", "!", "e070e0"],
	["read", "ACT_READ", "?", "f0f0f0"],
	["wield", "ACT_WIELD", ")", "a0c8f0"],
	["wear", "ACT_WEAR", "[", "a0c8f0"],
	["takeoff", "ACT_TAKEOFF", "[", "808890"],
	["puton", "ACT_PUTON", "=", "f0d040"],
	["remove", "ACT_REMOVE", "=", "908040"],
	["throw", "ACT_THROW", ")", "f0a040"],
	["fire", "ACT_FIRE", "}", "f0a040"],
	["zap", "ACT_ZAP", "/", "60c0f0"],
	["cast", "ACT_CAST", "+", "b080f0"],
	["pray", "ACT_PRAY", "_", "f0f0a0"],
	["open", "ACT_OPEN", "|", "c08040"],
	["close", "ACT_CLOSE", "+", "c08040"],
	["kick", "ACT_KICK", "k", "f06050"],
	["up", "ACT_UP", "<", "f0f0f0"],
	["down", "ACT_DOWN", ">", "f0f0f0"],
	["travel", "ACT_TRAVEL", "_", "60e080"],
	["@commands", "ACT_ALL_COMMANDS", "#", "f0f0f0"],
]

## Frontend buttons beside the message log: [id, label, tooltip].  Each does
## what its function key does (game_root.gd).
const FRONTEND := [
	["@help", "FKEY_HELP", "FKEY_HELP_HINT"],
	["@view", "FKEY_VIEW", "FKEY_VIEW_HINT"],
	["@camera", "FKEY_CAMERA", "FKEY_CAMERA_HINT"],
	["@inventory", "FKEY_INVENTORY", "FKEY_INVENTORY_HINT"],
	["@history", "HUD_HISTORY", "HUD_HISTORY_HINT"],
	["@menu", "FKEY_MENU", "FKEY_MENU_HINT"],
]

## Keys of the action bar's commands in NetHack's default bindings, used when
## the engine's table is not available (the tests compare them with it).
const DEFAULT_KEYS := {
	"search": "s", "wait": ".", "pickup": ",", "inventory": "i", "look": ":",
	"apply": "a", "eat": "e", "quaff": "q", "read": "r", "wield": "w", "wear": "W",
	"takeoff": "T", "puton": "P", "remove": "R", "throw": "t", "fire": "f",
	"zap": "z", "cast": "Z", "open": "o", "close": "c", "up": "<", "down": ">",
	"travel": "_",
}
## Ctrl-key defaults (key code 1..26)
const DEFAULT_CTRL := {"kick": 4}

## Actions offered for an inventory item, by its glyph's symbol (the object
## class): [command name, label].
const ITEM_ACTIONS := {
	"S_weapon": [["wield", "ACT_WIELD"], ["quiver", "ITEM_QUIVER"], ["throw", "ACT_THROW"],
		["apply", "ACT_APPLY"]],
	"S_armor": [["wear", "ACT_WEAR"], ["takeoff", "ACT_TAKEOFF"]],
	"S_ring": [["puton", "ACT_PUTON"], ["remove", "ACT_REMOVE"]],
	"S_amulet": [["puton", "ACT_PUTON"], ["remove", "ACT_REMOVE"]],
	"S_tool": [["apply", "ACT_APPLY"], ["puton", "ACT_PUTON"], ["remove", "ACT_REMOVE"],
		["wield", "ACT_WIELD"]],
	"S_food": [["eat", "ACT_EAT"], ["throw", "ACT_THROW"]],
	"S_potion": [["quaff", "ACT_QUAFF"], ["dip", "ITEM_DIP"], ["throw", "ACT_THROW"]],
	"S_scroll": [["read", "ACT_READ"]],
	"S_book": [["read", "ACT_READ"]],
	"S_wand": [["zap", "ACT_ZAP"], ["engrave", "ITEM_ENGRAVE"], ["apply", "ACT_APPLY"]],
	"S_coin": [["throw", "ACT_THROW"]],
	"S_gem": [["throw", "ACT_THROW"], ["rub", "ITEM_RUB"]],
	"S_rock": [["throw", "ACT_THROW"]],
	"S_ball": [["throw", "ACT_THROW"]],
	"S_chain": [],
	"S_venom": [],
}
## Offered for every item after its class's actions.
const ITEM_ALWAYS := [["drop", "ITEM_DROP"], ["throw", "ACT_THROW"], ["adjust", "ITEM_ADJUST"]]


## True for a command the player can give: not internal, not wizard-mode only,
## available in this build (the same rows the core's '#' prompt offers).
static func playable(cmd: Dictionary) -> bool:
	return int(cmd.get("flags", 0)) & (F_INTERNAL | F_WIZMODE | F_NOT_AVAILABLE) == 0


static func category_of(cmd: Dictionary) -> String:
	var name: String = cmd.get("name", "")
	if CATEGORY.has(name):
		return CATEGORY[name]
	if int(cmd.get("flags", 0)) & F_MOVEMENT:
		return CAT_MOVE
	return CAT_OTHER


## How a command is sent: {"key": code} for a plain or Ctrl key, else
## {"ext": index} ('#' and the command, see Session.send_extended).
static func send_spec(cmd: Dictionary) -> Dictionary:
	var key := int(cmd.get("key", 0))
	if key > 0 and key < 128:
		return {"key": key}
	return {"ext": int(cmd.get("index", -1))}


## The panel's entries: {category: [cmd, ...]} in CATEGORY_ORDER, commands in
## table order.
static func panel_entries(table: Array) -> Dictionary:
	var out := {}
	for c in CATEGORY_ORDER:
		out[c] = []
	for cmd in table:
		if playable(cmd):
			out[category_of(cmd)].append(cmd)
	return out


## The row of the engine's table named `name`, or {}.
static func find(table: Array, name: String) -> Dictionary:
	for cmd in table:
		if cmd.get("name", "") == name:
			return cmd
	return {}


## How the action bar sends command `name`: from the engine's table when it
## has the row, else from the default bindings.
static func action_spec(table: Array, name: String) -> Dictionary:
	var cmd := find(table, name)
	if not cmd.is_empty():
		return send_spec(cmd)
	if DEFAULT_KEYS.has(name):
		return {"key": String(DEFAULT_KEYS[name]).unicode_at(0)}
	if DEFAULT_CTRL.has(name):
		return {"key": DEFAULT_CTRL[name]}
	return {}


## The count prefix keys for `n` ("n20s"): digits, after 'n' when the number
## pad is on (digits then move).
static func count_keys(n: int, number_pad: bool) -> Array:
	if n <= 0:
		return []
	var out := []
	if number_pad:
		out.append("n".unicode_at(0))
	for ch in str(n):
		out.append(ch.unicode_at(0))
	return out


## How a key is written in the panel: "s", "^D", "M-a", "" for none.
static func key_label(key: int) -> String:
	if key <= 0:
		return ""
	if key == 127:
		return "^?"
	if key < 32:
		return "^" + String.chr(key + 64)
	if key >= 128 and key < 256:
		return "M-" + String.chr(key - 128)
	return String.chr(key)


## The actions for an inventory item whose glyph has symbol `symname`:
## [[command name, label], ...] without repeats.
static func item_actions(symname: String) -> Array:
	var out := []
	var seen := {}
	for a in ITEM_ACTIONS.get(symname, []) + ITEM_ALWAYS:
		if seen.has(a[0]):
			continue
		seen[a[0]] = true
		out.append(a)
	return out
