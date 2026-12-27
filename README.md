# PBZ Inventory Editor

An in-game inventory editor for **Phantom Blade Zero**, written as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod. Press **F6** after loading a save to browse and change items, materials, Remnant Dust, weapons, Phantom Edges, accessories, medicines, outfits and story items.

Version **1.7.0**. Tested on the Windows Steam build 26936481 with PBZ UE4SS v4.0.0, in Vietnamese and Simplified Chinese.

## Features

- Add or set exact quantities of ordinary items and materials, and add Remnant Dust.
- Claim weapons at a chosen level, Soul Temper owned weapons, and claim accessories and medicines.
- Claim duplicates of owned weapons (+5 level limit each) and accessories (+1 refine limit each) without another NG+ cycle.
- Revert an accessory's polish level to 0 and get back the Dust and materials the game charged.
- Restore weapon +N ranks that NG+ re-acquisition reset below what the weapon's level needs (only when changes are enabled).
- Unlock outfits that can be earned in the game. Save afterwards to keep them; they are shared by every save slot on the account.
- Fix extra copies of story items left by other trainers: turn on Fix extra copies in Advanced Settings, then reset one item to 1, or review the full list and reset all.
- Claim books, pages, letters, Memory Flowers and petals through the game's own pickup screen, so the game records their story tags and collection quests advance as if picked up in the world.
- See ownership at a glance: a blue corner dot marks entries you do not own and a red dot marks locked story items; hover for the status. Filter to unowned entries and track Owned x/y collection progress for books, Memory Flowers and equipment.
- Browse items by sub-tab (Upgrade Materials, Soul Materials, Books, Memory Flowers, Other Items) and search by localized name or internal ID; editor labels follow the game language (Vietnamese, Simplified Chinese, English).

See the [player guide](docs/player-guide.md) for details, limitations and the [Not covered](docs/player-guide.md#not-covered) list.

## Install

1. Close the game and back up `ProjectPBZ/Saved/SaveGames`.
2. Install PBZ UE4SS separately (see the player guide).
3. Extract the release ZIP into `platform/steam/ue4ss/Mods`, so the folder `PBZInventoryEditor` contains `Scripts` and `enabled.txt`.
4. Launch the game, load a save, close other menus and press **F6**.

The release ZIP enables changes. A source checkout ships `read_only = true` in `mod/PBZInventoryEditor/Scripts/config.lua`.

## Development

| Path | Purpose |
| --- | --- |
| `mod/PBZInventoryEditor/` | Mod source (Lua scripts and `enabled.txt`) |
| `tests/` | Pure policy and view tests |
| `scripts/check-lua.mjs` | Parses the Lua sources and runs the tests under Fengari (Lua 5.3) |
| `scripts/build-mod-package.ps1` | Builds and byte-verifies the release ZIP into `dist/` (PowerShell 7) |
| `scripts/install-inventory-preview.ps1` | Backs up saves and installs the mod into a local game for testing |

```bash
cd tools/lua-check && bun install && cd ../..
bun scripts/check-lua.mjs
pwsh ./scripts/build-mod-package.ps1
```

The real loader runs Lua 5.4 and the native UI is not emulated, so in-game testing is still required.

## License

[MIT](LICENSE). UE4SS and Phantom Blade Zero are separate works owned by their respective authors.
