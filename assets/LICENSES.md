# Asset sources and licences

The project as a whole links the NetHack game core, so the combined program
is distributed under the **NetHack General Public License** (NGPL, see
`thirdparty/NetHack/dat/license`).  Every asset listed here is either
original to this project or under a licence that allows redistribution
together with NGPL code.

| Asset | Where it lives | Source | Licence |
|---|---|---|---|
| Original 2D tileset (`tiles.png`, `glyph_map.json`) | committed in `godot/assets/tiles/` | Drawn procedurally by `tools/make_tileset.py` from the glyph table dumped by `nethack_native_test --dump-glyphs`.  No third-party artwork is used. | CC0 1.0 (public domain dedication) |
| Illustrated 2D tileset, the default (`tiles_illustrated.png`, `glyph_map_illustrated.json`) | committed in `godot/assets/tiles/` | Painted procedurally by `tools/make_illustrated_tileset.py` (shapes and gradients drawn in code) from the same glyph table.  Original to this project; no third-party artwork or pixels are used. | CC0 1.0 (public domain dedication) |
| Isometric tileset (`tiles_isometric.png`, `glyph_map_isometric.json`) | committed in `godot/assets/tiles/` | Painted procedurally by `tools/make_isometric_tileset.py` from the same glyph table: blocks and floors computed in code, figures and items drawn with the illustrated set's shapes.  Original to this project; no third-party artwork or pixels are used. | CC0 1.0 (public domain dedication) |
| Dungeon isometric tileset, the isometric view's default (`tiles_rltiles.png`, `glyph_map_rltiles.json`) | committed in `godot/assets/tiles/` | Built by `tools/make_rltiles_iso_tileset.py` from the two packs below, glyph by glyph as `tools/rltiles_iso_map.tsv` lists: tiles cut out of the sheets, Dungeon Crawl figures scaled 2x and stood on the isometric diamond, some recoloured or darkened; glyphs neither pack covers use the AI Theme cell. | CC-BY 3.0 (the RLTiles parts, attribution below), CC0 (the rest) |
| RLTiles 64x64 isometric tiles (`64x64.png`, `rltiles-pack.zip`) | `assets/third_party/rltiles-iso64/` | https://opengameart.org/content/64x64-isometric-roguelike-tiles, unchanged (checksums in `SOURCE.md`). By Mitsuhiro Itakura and the RLTiles artists (http://rltiles.sourceforge.net/author.html). | CC-BY 3.0 (https://creativecommons.org/licenses/by/3.0/); attribution in `ATTRIBUTION.txt`, shown with the licence URI under Options → Credits |
| Dungeon Crawl 32x32 tiles (`crawl-tiles-Oct-5-2010.zip`) | `assets/third_party/dungeon-crawl-32x32/` | https://opengameart.org/content/dungeon-crawl-32x32-tiles, unchanged (checksums in `SOURCE.md`). By Chris Hamons and the Dungeon Crawl Stone Soup developers and artists. | CC0 1.0 (`LICENSE.txt`) |
| AI Theme isometric tileset (`tiles_gothic.png`, `glyph_map_gothic.json`) | committed in `godot/assets/tiles/` | Painted procedurally by `tools/make_gothic_tileset.py` from the same glyph table: stone, wood, iron, water and light computed in code from shapes, gradients and hash-based noise; figures and items drawn with the illustrated set's shapes, then graded and lit in code.  Original to this project, in the general mood of dark fantasy dungeon games but copying, tracing or sampling no game's artwork, sprites, palette or characters; no image is read. | CC0 1.0 (public domain dedication) |
| Classic 2D tileset (`tiles_classic.png`, `glyph_map_classic.json`) | committed in `godot/assets/tiles/` | Converted by `tools/convert_share_tiles.py` from NetHack's `win/share/monsters.txt`, `objects.txt` and `other.txt` (the pinned submodule). | NGPL (same as NetHack) |
| 3D materials (`wall`, `floor`, `corridor`, `door`, `door_open`, `stairs`, `water`, `lava`, `tree`) | `godot/assets/3d/*.tres` | Hand-written Godot `StandardMaterial3D` resources using flat colours only; meshes are Godot primitives created in `map_view_3d.gd`. | CC0 1.0 |
| Application icon | `godot/assets/icons/app_icon.svg` | Hand-written SVG, original to this project. | CC0 1.0 |
| UI theme | `godot/assets/ui/theme.tres` | Hand-written `StyleBoxFlat` theme. | CC0 1.0 |
| CJK UI font (Noto Sans CJK SC Regular) | fetched into `godot/assets/fonts/` by `tools/fetch_fonts.py` | `notofonts/noto-cjk`, tag `Sans2.004`, checksum-verified; the licence text is fetched next to it as `godot/assets/fonts/LICENSE`. | SIL Open Font License 1.1 |
| NetHack data files (`nhdat`, Lua level files, `sysconf`) | staged into `godot/nethack_data/` by SCons | NetHack submodule (`NetHack-5.0.0_Released`) and `native/data/sysconf`. | NGPL |

## Third-party code

| Component | Version | Licence |
|---|---|---|
| NetHack | `NetHack-5.0.0_Released` (`16ff591`) | NGPL |
| Lua (bundled with NetHack) | NetHack's `submodules/lua` | MIT |
| godot-cpp | 10.0.0-stable (`507ed9d`) | MIT |
| Godot Engine (runtime, export templates) | 4.7.2-stable | MIT |

## Regenerating the tilesets

The tilesets are committed, and CI fails when a fresh regeneration differs
from them (`tools/check_tiles_current.py`).  After changing the glyph table or
a tile tool, regenerate them and commit the result:

```sh
build/<platform>/nethack_native_test --dump-glyphs build/GLYPHS.tsv
python3 tools/make_tileset.py build/GLYPHS.tsv godot/assets/tiles
python3 tools/make_illustrated_tileset.py build/GLYPHS.tsv godot/assets/tiles
python3 tools/make_isometric_tileset.py build/GLYPHS.tsv godot/assets/tiles
python3 tools/make_gothic_tileset.py build/GLYPHS.tsv godot/assets/tiles
python3 tools/make_rltiles_iso_tileset.py build/GLYPHS.tsv godot/assets/tiles
python3 tools/convert_share_tiles.py build/GLYPHS.tsv thirdparty/NetHack/win/share godot/assets/tiles
python3 tools/check_glyph_coverage.py build/GLYPHS.tsv godot/assets/tiles
```

Without the native toolchain, take the files from the `tiles-regen` artifact
of the branch's CI run instead: the Linux job uploads its regeneration, with
the `GLYPHS.tsv` it came from, before it checks the committed files.

`tools/make_contact_sheet.py` lays chosen tiles out on one image for review.

The CJK font is not committed; `python3 tools/fetch_fonts.py` fetches it.

Anyone adding artwork must add a row above with its source and licence;
only CC0, CC-BY, OFL, MIT/BSD or NGPL material is accepted.
