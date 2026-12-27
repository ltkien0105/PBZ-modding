# PBZ Inventory Editor 1.7.0

Open the editor with **F6** after loading a save and closing other menus. The editor uses a mouse and keyboard. Search by localized item name or internal ID, hover over an icon for its name, and click it to open details. Use the arrows to change pages. Editor labels follow the game's text language, with Vietnamese, Simplified Chinese, and English fallback.

## Install

1. Close the game and back up your saves in ProjectPBZ/Saved/SaveGames.
2. Install [PBZ UE4SS v4.0.0](https://www.nexusmods.com/phantombladezero/mods/13) separately. Its loader files go beside platform/steam/PBZ.exe.
3. Extract PBZInventoryEditor-1.7.0.zip into platform/steam/ue4ss/Mods. The resulting mod folder contains Scripts and enabled.txt. Back up your old config.lua before updating, since the archive replaces it.
4. Launch the game, load a save and press F6. The release ZIP enables inventory changes. For read-only browsing, set read_only = true in the mod's Scripts/config.lua before launching.

## Change inventory

- **Item sub-tabs:** the Items tab is split into Upgrade Materials (including Remnant Dust), Soul Materials, Books, Memory Flowers and Other Items. Search looks within the selected sub-tab. Unreleased entries without a localized name are not listed.
- **Items** supports **Add** and **Set quantity** for supported ordinary items and materials. With 5 owned, entering 10 in Add gives 15. In Set quantity it gives 10. Set quantity can also reduce the count, including to zero.
- **Remnant Dust** uses Add. Search for Remnant Dust or Bụi Tàn Dư.
- **Main Weapon** and **Phantom** let you claim a supported unowned weapon at a chosen level, up to the limit reported by the game.
- **Weapon duplicates:** select an owned base weapon and click Claim duplicate to increase its duplicate rank by one and its level limit by 5, without requiring another NG+ cycle. The existing level and Soul Temper state are preserved. The limit is at most 60 and also respects each weapon's upgrade data. Starter weapons remain locked; Soul Temper entries keep their separate upgrade action.
- **Blackstone and Shaqi Amber:** claiming these materials or their fragments opens the game's pickup interface. Close all pickup messages normally so the game applies its attribute effects. Fragment composition consumes the materials required by the game's recipe; the resulting fragment count can be lower than the entered quantity. The game's attribute thresholds still apply.
- **Accessories** and **Medicine** let you claim supported unowned gear once. Claiming medicine does not auto-equip it.
- **Accessory duplicates:** select an owned accessory and click Claim duplicate to raise its refine limit by one, without requiring another NG+ cycle. The current refine level is preserved. The limit rises by at most +6 and also respects each accessory's data. Medicine has no duplicate action because extra copies do not raise its level limit in the game.
- **Accessory polish revert:** select an owned accessory with polish level above 0 and click Revert, then Confirm revert. The polish level returns to 0 and the Dust and materials the game charged for each level are refunded. If the accessory is equipped, re-equip it to refresh its effect.
- **Weapon +N repair:** when re-acquiring a weapon in NG+ resets its duplicate rank below what its current level needs (for example a level-60 weapon showing +2), the editor raises the rank to the minimum that level requires. It runs when F6 opens and after the game recalculates ranks or grants a weapon. It never lowers a rank, never exceeds +6, and is off when read_only = true.
- **Soul Temper** applies to supported main weapons and Phantom Edges. Select the Soul Temper form after obtaining the base weapon. The editor upgrades the existing weapon. You can inspect the effect through the in-game Soul Temper NPC.
- **Story items:** books, pages, letters, Memory Flowers and petals can be claimed once each. F6 closes and the game's own pickup screen opens; close it normally so the game records the item's story tag, the same as picking it up in the world. Pages and petals are named after their book or flower, for example "Letter title · Book · Page 7".
- Some story items stay locked with a hint: pages whose book you do not own, and Memory Flowers that have petals (claim the petals and the game composes the flower).
- A quest start or monologue tied to a location happens when you are in that area: immediately if you claim the item there, otherwise when you travel back.
- **Outfits** lists the outfits you own and the ones you can still earn in the game. Select a locked outfit and click Unlock. **Save the game afterwards**, or the outfit is lost when you load a save. Once saved, every save slot on the account has it, and the editor cannot lock it again. Paid outfits you do not own are not listed.
- **Fix extra copies:** some trainers leave several copies of a book, page, letter, Memory Flower or petal that normally exists once. Open **Advanced Settings** at the top right and turn on Fix extra copies. A **Reset to 1** button then appears on the detail screen of any such item you own more than once. **Reset all** in the same window lists every affected item and changes them only after you confirm. The setting turns off when the game restarts. Resetting removes the extra copies but does not take back stats that already stacked. Save the game to keep the change.
- **Show read-only items** starts off. Enable it to browse entry types the editor cannot change.
- **Ownership at a glance:** a blue dot in a card's top-right corner marks an entry you do not own; a red dot marks a story item you do not own that is locked, for example a page whose book you lack. Hover a card for its status, such as "Owned: 5" or "Not owned · Obtain the book first."
- **Only unowned** hides entries you already own, in every tab. **Owned x/y** at the right shows your collection progress in the Books and Memory Flowers sub-tabs and in the equipment tabs; Soul Temper forms are not counted. Both update right after a claim from the editor.

Let the game save normally. The mod reads counts or ownership back after an edit. If it reports a mismatch, preserve the log before trying again.

## Not covered

| Not supported | Why |
| --- | --- |
| Quest starts and monologues tied to a pickup spot happening right away | The area around the original pickup spot reacts to the item. If you claim the item elsewhere, the event happens when you return to that area. The original pickup stays in the world but does not repeat the event. |
| Memory Flowers that have petals | The game builds the flower from its petals; a direct grant could apply its effect twice. Claim the petals instead. |
| Removing weapons, accessories, medicines, or your last copy of a story item | Only ordinary item quantities and extra copies of story items have a verified removal path. |
| Locking an outfit again, or paid outfits | Unlocked outfits belong to the account. Restore a full save backup to undo an unlock. |
| Repairing quests that are already stuck | There is no verified way to repair a quest state. Restore a backup. |
| Controller input, other game builds or loaders | Tested only with keyboard and mouse on the Windows Steam build and the PBZ UE4SS version above. |

## Compatibility and troubleshooting

Version 1.7.0 was checked on Steam build 26936481 in Vietnamese: Reset to 1 on a Memory Flower and a book, Reset all on 18 items (after saving, only those items changed in the save file), and the Outfits tab, including outfits still present in the save after unlocking and saving. Earlier, version 1.6.0 was checked on the same build: ownership dots and their placement in the item and equipment grids, the Only unowned filter (11 of 33 upgrade materials, 138 of 240 books) and the Books progress (102/240). Reading ownership for a whole sub-tab took under 20 ms. Version 1.5.0 was checked on Steam build 26936481 in Vietnamese and Simplified Chinese: item sub-tabs, repeated F6 opens, a language and save change, an accessory polish revert from levels 2 and 1 with refunds matching the game's cost, and a story page claim. After a save and reload, reverted accessories stayed at polish level 0 with the refunded Dust kept, and two accessory duplicates kept their raised refine limit. In an NG+ save, picking up an owned level-37 weapon again made the game drop it from +2 to +1; the weapon +N repair restored +2 right after the pickup, with no F6 action needed, and the save kept +2 after a reload. Version 1.4.1 was checked on Steam build 26936481 with PBZ UE4SS v4.0.0 (Git 30afe5ff) in Vietnamese and Simplified Chinese. Equipment whose localized name the game does not expose, as happens for most weapons, Phantom Edges and medicines in Simplified Chinese, is listed under the name from the game data instead of being hidden. Earlier development checks used the Windows Steam installation and PBZ UE4SS listed above. Selected weapons, accessories, quantity changes and Soul Temper paths were exercised in development builds. In 1.2.1 previews, main-weapon duplicates reached +2 and a Phantom duplicate reached +1; their limits persisted after save/load. Fragment composition and pickup messages worked for both materials; a Blackstone grant increased Attack/ShachiAttack and retained both increases after save/load. In a 1.3.0 preview, an accessory duplicate raised its refine limit from 1 to 2. In 1.4.0 previews, a quest page advanced its quest after the pickup screen closed, a final petal composed its Memory Flower and raised HP, a first petal left its flower uncomposed, and the results persisted after save/load. The packaged ZIP was checked separately for contents and script integrity.

For an issue, preserve platform/steam/ue4ss/UE4SS.log before restarting and include the mod version, game build, affected item and steps to reproduce. To uninstall, close the game and remove only its PBZInventoryEditor folder. To undo changes already saved by the game, restore your own backup with the game closed.

Project source and documentation are MIT licensed. The runtime archive contains the mod scripts and enabled.txt. UE4SS is a separate dependency.
