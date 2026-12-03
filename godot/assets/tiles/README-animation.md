# Animation frames in an isometric glyph map

An isometric tileset (`glyph_map_<set>.json` with `"projection": "isometric"`)
may animate some of its glyphs: an **idle** loop that plays all the time a
glyph is in view, and an **attack** clip that plays once when the creature
it shows fights.  The isometric view (`godot/scripts/game/map_view_iso.gd`)
plays them; the 2D and 3D views ignore them.

A glyph map without the `animation` object, or a glyph it gives no clip,
draws exactly as before: one static cell.

## The `animation` object

```json
"animation": {
  "version": 1,
  "image": "tiles_gothic_frames.png",
  "columns": 100,
  "facing": "none",
  "clips": [
    {"idle": [-1, 0, -1, 1], "idle_ms": 260, "attack": [0, 2, 0], "attack_ms": 90}
  ],
  "glyphs": [-1, -1, 0, 0, 1, -1]
}
```

| Field | Meaning |
|---|---|
| `version` | `1`.  A map with another version is drawn static. |
| `image` | Optional.  The frames atlas, a PNG next to the glyph map.  Its cells are the main atlas's `cell_size`, laid out `columns` to a row from the top left, like the main atlas.  Absent: frame numbers are cells of the main atlas itself. |
| `columns` | Cells per row of `image` (absent `image`: ignored, the main atlas's `columns` holds). |
| `facing` | Which way the attack frames lunge on screen: `"none"` (toward the viewer; never mirrored), `"right"` or `"left"` (mirrored horizontally when the target is on the other side of the attacker on screen). |
| `clips` | The distinct clips.  Each has `idle` and/or `attack`. |
| `glyphs` | One entry per glyph, `count` long: the index into `clips` of that glyph's clip, or `-1` for none (static). |

A clip:

| Field | Meaning |
|---|---|
| `idle` | 2 to 4 frame numbers, played in a loop. |
| `idle_ms` | How long each idle frame shows, in milliseconds (40–2000). |
| `attack` | 2 or 3 frame numbers, played once; then the idle loop resumes. |
| `attack_ms` | How long each attack frame shows, in milliseconds (40–2000). |

A **frame number** `n >= 0` is cell `n` of the frames atlas (`image`, or the
main atlas when there is none): column `n % columns`, row `n / columns`.
`-1` is the glyph's own static cell in the main atlas, so a loop can return
to the still pose without storing it twice.

Either half of a clip may be left out: a clip with only `attack` stands still
until it fights, one with only `idle` never shows an attack.  A clip whose
`idle` or `attack` has the wrong number of frames, or names a cell past the
end of its atlas, is treated as absent (that half is not played).

## What a frame holds

A frame is a whole cell drawn in place of the static cell: same size, same
anchor, same footprint, and, when the map says `"floor_in_sprites": true`,
the floor under the figure included, exactly as in the static cell.  Only
the figure (and its shadow) should move between frames, so the floor does
not shimmer.

Idle frames move little: a breath, a bob of a pixel or two, a sway of a
limb or tail, a hover for floating creatures, a wobble for jellies, a
flicker for glowing ones.  Attack frames lean or lunge toward the facing
direction and back.

## How the view plays them

- Only creatures in view animate; remembered cells stay on their static
  cell.
- Each map cell starts its idle loop at its own phase (a hash of its
  position), so a room does not breathe in unison.
- The attack clip plays on the attacker's cell when the engine reports a
  melee hit or miss involving it, then the idle loop resumes.
- Options → Animations (on by default) turns all of it off: every glyph
  draws its static cell, and the frames atlas is not loaded.

## Making a set with frames

`tools/make_gothic_tileset.py` and `tools/make_isometric_tileset.py` write
`tiles_<set>_frames.png` and the `animation` object for every monster, pet,
ridden, detected and hero glyph.  A set made from drawn frames (a pixel-art
pack with a 2-frame idle and a 2-frame attack, say) can put them in its own
frames atlas, or in spare cells of its main atlas with no `image`, and point
each glyph at a clip such as:

```json
{"idle": [0, 1], "idle_ms": 300, "attack": [2, 3], "attack_ms": 100}
```
