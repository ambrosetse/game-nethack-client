extends RefCounted
## The in-game credits: where the artwork comes from and under which licence
## (assets/LICENSES.md has the full table).

## Shipped verbatim, as the RLTiles pack's licence page asks
## (assets/third_party/rltiles-iso64/ATTRIBUTION.txt; a test keeps them equal).
const RLTILES_ATTRIBUTION := "Part of (or All) the graphic tiles used in this program is the public domain roguelike tileset 'RLTiles'. Some of the tiles have been modified by NetHack-Godot contributors. You can find the original tileset at:\nhttp://rltiles.sf.net"

## The RLTiles pack's licence, shown with its attribution.
const RLTILES_LICENCE := "CC-BY 3.0: https://creativecommons.org/licenses/by/3.0/"

const KEYS := ["CREDITS_DUNGEON", "CREDITS_CRAWL", "CREDITS_OWN", "CREDITS_NETHACK"]


## The credits text in the current language, attribution included.
static func text() -> String:
	var parts: PackedStringArray = []
	for key in KEYS:
		parts.append(TranslationServer.translate(key))
	parts.append(RLTILES_ATTRIBUTION + "\n" + RLTILES_LICENCE)
	return "\n\n".join(parts)
