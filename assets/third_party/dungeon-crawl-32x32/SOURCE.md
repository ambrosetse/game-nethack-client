# Dungeon Crawl 32x32 tiles

The tiles of Dungeon Crawl Stone Soup, from
https://opengameart.org/content/dungeon-crawl-32x32-tiles

- Author: Chris Hamons (maintainer) and the Crawl Stone Soup developers and
  artists — the full list is `crawl-tiles Oct-5-2010/utility/Filtered List.txt`
  inside the zip.
- Licence: CC0 1.0 (`LICENSE.txt`, extracted from the zip unchanged). No
  attribution is required; the pack's `README.txt` asks that users credit the
  developers and artists and say where the tiles came from, which
  `assets/LICENSES.md`, the README and the in-game credits do.

| File | Downloaded from | SHA-256 |
|---|---|---|
| `crawl-tiles-Oct-5-2010.zip` (published as `crawl-tiles Oct-5-2010.zip`) | https://opengameart.org/sites/default/files/crawl-tiles%20Oct-5-2010.zip | `b7b4f105ebdaf94602dc95c64980d71ee262750c0216d23be09a768af0b23ed2` |

The zip is unchanged; `tools/make_rltiles_iso_tileset.py` reads the tiles it
needs from it, scales them 2x (nearest neighbour) and stands them on the
isometric diamond.
