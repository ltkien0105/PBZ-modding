local view = dofile("mod/PBZInventoryEditor/Scripts/catalog-view.lua")
for _, culture in ipairs({ "vi", "vi-VN", "VI-vn" }) do assert(view.editorLanguage(culture) == "vi") end
for _, culture in ipairs({ "zh", "zh-Hans", "zh-CN", "zh-Hant-TW" }) do assert(view.editorLanguage(culture) == "zh") end
for _, culture in ipairs({ "en-US", "en", "ja-JP", "", "Chinese" }) do assert(view.editorLanguage(culture) == "en") end
assert(view.editorLanguage(nil) == "en")
assert(view.isEditable({ itemType = 0 }))
assert(view.isEditable({ itemType = 2 }) and view.isStory({ itemType = 2 }))
assert(not view.isEditable({ itemType = 6 }) and not view.isStory({ itemType = 6 }))
assert(not view.isStory({ itemType = 0 }) and not view.isStory({ equipment = "weapon", itemType = 1 }))
assert(view.isEditable({ kind = "dust" }))
assert(not view.isEditable({ kind = "unsupported-currency" }))
for itemType = 1, 5 do assert(view.isEditable({ itemType = itemType }) and view.isStory({ itemType = itemType })) end
-- Pure filtering records are test inputs, not fabricated in-game catalog data.
local rows = {
    { itemType = 0, searchName = "broadplate metal", searchId = "weapon_material_07" },
    { itemType = 0, searchName = "test key", searchId = "key" },
    { itemType = 0, searchName = "a.b", searchId = "treasure" },
}
assert(#view.filter(rows, "metal") == 1)
assert(#view.filter(rows, "_07") == 1)
assert(#view.filter(rows, ".") == 1)
assert(#view.filter(rows, "%") == 0)
assert(#view.filter(rows, "") == 3)
assert(view.nameCandidate("Broadplate Metal", "Weapon_Material_07", "I_000006") == "Broadplate Metal")
assert(view.nameCandidate(" Polished Metal ", "item", "key") == "Polished Metal")
for _, raw in ipairs({ "", "None", "I_000006", "F_0123", "FS_0123", "item", "key" }) do
    assert(view.nameCandidate(raw, "item", "key") == nil)
end
-- A prefix alone must not remove a real named item.
assert(view.nameCandidate("F_Stone amulet", "item", "key") == "F_Stone amulet")
rows[#rows + 1] = { itemType = 0, searchName = "internal", searchId = "fs_001", showInCatalog = false }
assert(#view.filter(rows, "") == 3)
assert(#view.filter(rows, "fs_001") == 0)
local mixed = {
    { itemType = 0, searchName = "fragment", searchId = "ac_drinkcost_4" },
    { itemType = 1, searchName = "book", searchId = "book_1" },
    { itemType = 4, searchName = "flower", searchId = "fa_1" },
    { itemType = 6, searchName = "unknown", searchId = "unknown_1" },
}
assert(#view.filter(mixed, "", true) == 4)
local currencyAndItems = {
    { kind = "dust", searchName = "bụi tàn dư remnant dust", searchId = "pbzinventoryeditor.remnantdust" },
    mixed[1], mixed[2],
}
assert(#view.filter(currencyAndItems, "", false) == 3)
assert(view.filter(currencyAndItems, "bụi", false)[1].kind == "dust")
assert(view.filter(currencyAndItems, "remnant dust", false)[1].kind == "dust")
assert(view.filter(currencyAndItems, "remnantdust", false)[1].kind == "dust")
assert(#view.filter(currencyAndItems, "flower", false) == 0)
assert(#view.filter(mixed, "", false) == 3)
assert(#view.filter(mixed, "unknown", false) == 0)
assert(#view.filter(mixed, "unknown", true) == 1)
assert(view.filter(mixed, "fragment", false)[1].searchId == "ac_drinkcost_4")
assert(#view.filter(mixed, "book", false) == 1)
assert(#view.filter(mixed, "flower", false) == 1)
assert(#view.filter(mixed, "flower", true) == 1)
assert(#view.filter(mixed, "", true) == 4)
local allTabs = {
    currencyAndItems[1], mixed[1], mixed[2],
    { equipment = "weapon", searchName = "blade", searchId = "wp_1" },
    { equipment = "shaqi", searchName = "blade", searchId = "pe_1" },
    { equipment = "accessory", searchName = "accessory", searchId = "ac_1" },
    { equipment = "medicine", searchName = "medicine", searchId = "med_1" },
}
assert(#view.filter(allTabs, "", false, "items") == 3)
assert(#view.filter(allTabs, "", true, "items") == 3)
assert(view.filter(allTabs, "blade", false, "weapon")[1].equipment == "weapon")
assert(#view.filter(allTabs, "blade", false, "weapon") == 1)
assert(view.filter(allTabs, "blade", false, "shaqi")[1].equipment == "shaqi")
assert(#view.filter(allTabs, "blade", false, "shaqi") == 1)
assert(#view.filter(allTabs, "", false, "medicine") == 1)
assert(#view.filter(allTabs, "", false, "accessory") == 1)
assert(#view.filter(allTabs, "accessory", true, "weapon") == 0)
local page, pages, first, last = view.page(0, 999, 6)
assert(page == 1 and pages == 1 and first == 1 and last == 0)
page, pages, first, last = view.page(13, 999, 6)
assert(page == 3 and pages == 3 and first == 13 and last == 13)
page, pages, first, last = view.page(13, -1, 6)
assert(page == 1 and pages == 3 and first == 1 and last == 6)
local centered = assert(view.iconFrame(38, 38, 57, 57, 96))
assert(math.abs(centered.scale * 20 / 96 - 0.48) < 0.000001)
assert(centered.x == 0 and centered.y == 0)
local offset = assert(view.iconFrame(4, 60, 15, 75, 96))
assert(offset.x > 0 and offset.y < 0)
assert(view.iconFrame(1, 1, 1, 1, 96).scale == 8)
assert(view.iconFrame(1, 1, 47, 20, 96) == nil)
assert(view.iconFrame(1, 1, 20, 48, 96) == nil)
assert(view.iconFrame(96, 96, -1, -1, 96) == nil)
-- Item sub-tabs filter only the Items tab; equipment tabs ignore the category.
local categorized = {
    { itemType = 0, category = "upgrade", searchName = "metal", searchId = "weapon_material_01" },
    { itemType = 0, category = "soul", searchName = "soul", searchId = "tu_01001" },
    { itemType = 2, category = "book", searchName = "letter", searchId = "r_01005" },
    { equipment = "weapon", searchName = "blade", searchId = "wp_1" },
}
assert(#view.filter(categorized, "", false, "items", "upgrade") == 1)
assert(#view.filter(categorized, "", false, "items", "book") == 1)
assert(#view.filter(categorized, "letter", false, "items", "upgrade") == 0)
assert(#view.filter(categorized, "", false, "items") == 3)
assert(#view.filter(categorized, "", false, "weapon", "upgrade") == 1)
-- Unowned-only filtering leaves out rows known to be owned and keeps rows whose ownership is unknown.
local collection = {
    { id = "B1", itemType = 1, category = "book", searchName = "book one", searchId = "b1" },
    { id = "B2", itemType = 1, category = "book", searchName = "book two", searchId = "b2" },
    { id = "B3", itemType = 1, category = "book", searchName = "book three", searchId = "b3" },
    { id = "M1", itemType = 0, category = "upgrade", searchName = "metal", searchId = "m1" },
    { id = "W1", equipment = "weapon", searchName = "blade", searchId = "w1" },
    { id = "W1.Soul", equipment = "weapon", soulPreview = true, searchName = "blade soul", searchId = "w1.soul" },
    { id = "W2", equipment = "weapon", searchName = "spear", searchId = "w2", showInCatalog = false },
}
local owned = { B1 = true, B2 = false, M1 = true, W1 = true, ["W1.Soul"] = false }
local unowned = view.filter(collection, "", false, "items", "book", owned)
assert(#unowned == 2 and unowned[1].id == "B2" and unowned[2].id == "B3")
assert(#view.filter(collection, "two", false, "items", "book", owned) == 1)
assert(#view.filter(collection, "", false, "items", "book") == 3)
local have, total = view.progress(collection, "items", "book", owned)
assert(have == 1 and total == 3)
assert(view.progress(collection, "items", "upgrade", owned) == nil)
have, total = view.progress(collection, "weapon", nil, owned)
assert(have == 1 and total == 1, "Soul Temper forms and hidden rows are not collection entries")
assert(#view.filter(collection, "", false, "weapon", nil, owned) == 1)
print("Catalog filters, pagination and accessory framing, item sub-tabs, unowned filter and progress: passed")
