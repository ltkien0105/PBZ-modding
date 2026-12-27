local Inventory = {}
local Policy = require("quantity-policy")
local UEHelpers = require("UEHelpers")
local View = require("catalog-view")
local TABLE_PATH = "/Game/PBZContent/DataTable/Item/DT_InventoryData.DT_InventoryData"
local DUST_ID = "PBZInventoryEditor.RemnantDust" -- Editor identity, never passed as a game item ID.
local DUST_ICON = "/Game/PBZContent/UI/Texture/PauseMenu/T_Dust_V2.T_Dust_V2"
local DUST_ITEM = { id = DUST_ID, kind = "dust" }
local SOUL_PREVIEW_NAMES = {
    ChiZheCanJian = "The Fanatic's Drunken Sword",
    LuanYing = "Tianmiao Wild Oriole Sword",
    Double = "Shadowless Edge",
    Long = "Blazing Edge",
    Tang = "Infernal Rouge",
}
local EQUIPMENT = {
    weapon = { table = "DT_WeaponData", struct = "WeaponData", name = "WeaponName", normal = true, lookup = "GetMainWeaponTableData",
        search = "Weapon Vũ khí 武器" },
    shaqi = { table = "DT_ShaqiWeaponData", struct = "ShaqiWeaponData", name = "WeaponName", normal = false, lookup = "GetShaqiWeaponTableData",
        search = "Weapon Shaqi Phantom Edge Vũ khí 武器" },
    accessory = { table = "DT_Accessory", struct = "AccessoryData", name = "AccessoryName", lookup = "GetAccessoryData",
        search = "Talisman Accessory Bùa Phụ kiện 饰品" },
    medicine = { table = "DT_MedicineTable", struct = "PBZMedicineDataStruct", name = "Name", lookup = "GetMedicineData",
        icon = "SoftTexture", search = "Medicine Bí dược 秘药" },
    outfit = { table = "DT_PBZAppearanceTable", struct = "PBZAppearanceStruct", name = "AppearanceName",
        icon = "AppearanceTexture", search = "Outfit Appearance Trang phục 外观" },
}
local OUTFIT_TYPE = 4 -- EAppearanceType::Outfit; other rows are body parts of an outfit.

local function soulData(row, group)
    if group == "shaqi" then return row.ShaChiWeaponSnapSoulData end
    return row.WeaponSnapSoulData
end

local function hasSoulData(soul, group)
    local textId = soul.SnapSoulTextID:ToString()
    if textId ~= "" and textId ~= "None" then return true end
    if group ~= "shaqi" then return false end
    local nameKey = soul.WeaponSnapSoulName.Key:ToString()
    return nameKey ~= "" and nameKey ~= "None"
end

local function starterWeapon(rowKey)
    if rowKey == "木制黑伤" then return "wooden-spear", 1 end
    if rowKey:find("木制黑伤(", 1, true) == 1 or rowKey:find("木制黑伤（", 1, true) == 1 then
        return "wooden-spear", 2
    end
    if rowKey == "黑伤" then return "black-spear", 1 end
    if rowKey:find("黑伤(", 1, true) == 1 or rowKey:find("黑伤（", 1, true) == 1
        or rowKey == "黑魔伤（序章）" then return "black-spear", 2 end
end

function Inventory.valid(object)
    return object ~= nil and object:IsValid()
end

local function sameWorld(object, world)
    return Inventory.valid(object) and Inventory.valid(object:GetWorld())
        and object:GetWorld():GetAddress() == world:GetAddress()
end

local subsystemWorld, subsystems = nil, {}

local function subsystem(className, world)
    local address = world:GetAddress()
    if subsystemWorld ~= address then subsystemWorld, subsystems = address, {} end
    local cached = subsystems[className]
    if Inventory.valid(cached) and sameWorld(cached, world) then return cached end
    local found
    for _, object in ipairs(FindAllOf(className) or {}) do
        if sameWorld(object, world) then
            if found then error("Multiple matching " .. className .. " instances; refusing to guess.") end
            found = object
        end
    end
    assert(found, className .. " is unavailable. Load a save first.")
    subsystems[className] = found
    return found
end

function Inventory.context()
    local controller = UEHelpers.GetPlayerController()
    assert(Inventory.valid(controller), "Local player controller is unavailable.")
    local world = controller:GetWorld()
    assert(Inventory.valid(world) and Inventory.valid(controller.Pawn), "Load a save and wait for the player to spawn.")
    local pipeline = subsystem("EventPipelineManager", world)
    assert(pipeline.LoadComplete == true, "The game is still loading.")
    return {
        controller = controller,
        pawn = controller.Pawn,
        world = world,
        backpack = subsystem("PBZBackPackSubsystem", world),
        pipeline = pipeline,
    }
end

-- Every count, icon and refresh revalidates this, so it must never rescan the object array
-- (GetPlayerController and FindAllOf walk every UObject). Cached pointers are revalidated in
-- place instead; a map change invalidates them and the LoadMap pre-hook closes the menu.
function Inventory.assertCurrent(context)
    local valid = Inventory.valid(context.world) and Inventory.valid(context.pawn)
        and Inventory.valid(context.backpack) and Inventory.valid(context.pipeline)
        and Inventory.valid(context.controller)
    if valid then
        local pawnWorld, backpackWorld = context.pawn:GetWorld(), context.backpack:GetWorld()
        valid = Inventory.valid(pawnWorld) and pawnWorld:GetAddress() == context.world:GetAddress()
            and Inventory.valid(backpackWorld) and backpackWorld:GetAddress() == context.world:GetAddress()
    end
    assert(valid, "World or inventory changed. Close and reopen the menu.")
    return context
end

local textLibrary, intlLibrary, systemLibrary, inventoryTable, dustLibrary
local equipmentTables = {}

local function kismetText()
    if Inventory.valid(textLibrary) then return textLibrary end
    textLibrary = StaticFindObject("/Script/Engine.Default__KismetTextLibrary")
    assert(Inventory.valid(textLibrary), "The engine text library is unavailable.")
    return textLibrary
end

local function kismetSystem()
    if Inventory.valid(systemLibrary) then return systemLibrary end
    systemLibrary = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    assert(Inventory.valid(systemLibrary), "The engine asset library is unavailable.")
    return systemLibrary
end

local function inventoryData()
    if Inventory.valid(inventoryTable) then return inventoryTable end
    inventoryTable = StaticFindObject(TABLE_PATH)
    assert(Inventory.valid(inventoryTable), "Inventory table is unavailable.")
    return inventoryTable
end

local function dustApi()
    if Inventory.valid(dustLibrary) then return dustLibrary end
    dustLibrary = StaticFindObject("/Script/ProjectPBZ.Default__PBZBlueprintFunctionLibrary")
    assert(Inventory.valid(dustLibrary), "The game's Dust library is unavailable.")
    return dustLibrary
end

local function appearance(context)
    local library = StaticFindObject("/Script/ProjectPBZ.Default__PBZAppearanceComponent")
    assert(Inventory.valid(library), "The game's outfit library is unavailable.")
    local component = library:GetPBZAppearanceComponent(context.controller)
    assert(Inventory.valid(component), "The player's wardrobe is unavailable.")
    local owner = component:GetOwner()
    assert(Inventory.valid(owner) and owner:GetAddress() == context.pawn:GetAddress(),
        "The wardrobe does not belong to the current player. Reopen the editor.")
    return component
end

local function displayName(pipeline, row, id)
    local key = row.ItemName.Key:ToString()
    for _, method in ipairs({ "Conv_LocTextToString", "Conv_LocTextToText" }) do
        local ok, value = pcall(function() return pipeline[method](pipeline, row.ItemName):ToString() end)
        local name = ok and View.nameCandidate(value, id, key)
        if name then return name end
    end
    local localized, result = pcall(function()
        local out = {}
        local found = kismetText():FindTextInLocalizationTable(row.ItemName.Namespace:ToString(), key, out, "")
        return found and out.OutText and out.OutText:ToString() or ""
    end)
    local name = localized and View.nameCandidate(result, id, key)
    if name then return name end
    local cached, value = pcall(function() return row.ItemName.ValueCache:ToString() end)
    return cached and View.nameCandidate(value, id, key) or nil
end

function Inventory.language(context)
    Inventory.assertCurrent(context)
    if not Inventory.valid(intlLibrary) then
        intlLibrary = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
    end
    assert(Inventory.valid(intlLibrary), "The engine localization library is unavailable.")
    local language = intlLibrary:GetCurrentLanguage():ToString()
    assert(language ~= "", "The active text language is unavailable.")
    return language
end
function Inventory.fold(value)
    return kismetText():TextToLower(FText(value)):ToString()
end
local function equipmentTable(spec)
    local cached = equipmentTables[spec.table]
    if Inventory.valid(cached) then return cached end
    local path = "/Game/PBZContent/DataTable/UI/" .. spec.table .. "." .. spec.table
    local data = StaticFindObject(path)
    if not Inventory.valid(data) and type(LoadAsset) == "function" then data = LoadAsset(path) end
    assert(Inventory.valid(data), "Equipment table is not loaded: " .. spec.table)
    local rowStruct = data:GetRowStruct()
    assert(Inventory.valid(rowStruct) and rowStruct:GetFullName():match("[^.]+$") == spec.struct,
        "Unsupported equipment table layout: " .. spec.table)
    equipmentTables[spec.table] = data
    return data
end

function Inventory.setIcon(context, image, item, detail)
    Inventory.assertCurrent(context)
    image:SetBrushResourceObject(nil)
    local system = kismetSystem()
    if item.kind == "dust" then
        local path = system:MakeSoftObjectPath(DUST_ICON)
        image:SetBrushFromSoftTexture(system:Conv_SoftObjPathToSoftObjRef(path), true)
        return
    end
    if item.equipment then
        local spec = EQUIPMENT[item.equipment]
        local row = equipmentTable(spec):FindRow(item.rowName)
        assert(row, "Equipment row is unavailable.")
        local function usable(candidate)
            if not candidate then return nil end
            local path = system:Conv_SoftObjectReferenceToString(candidate):ToString()
            if path ~= "" and path ~= "None" then return candidate end
        end
        local texture
        if item.soulPreview then
            local soul = soulData(row, item.equipment)
            image:SetBrushFromSoftTexture(usable(soul.RenderIcon) or usable(soul.WeaponIcon) or row.Icon, true)
            return
        end
        if item.equipment == "medicine" then
            texture = usable(row.HighPrecisionTexture)
        elseif item.equipment == "outfit" then
            texture = usable(row.AppearanceTexture) -- One outfit has a full-body high-precision image, so keep the uniform portraits.
        elseif spec.normal ~= nil then
            local ok, render = pcall(function()
                return usable(context.backpack:GetWeaponRenderIconFindTable(FName(item.gameId), spec.normal))
            end)
            if ok then texture = render end
            texture = texture or usable(row.RenderIcon)
        else
            texture = usable(row.HighPrecisionTexture)
            if not texture then
                local ok, icon = pcall(function()
                    return usable(context.backpack:GetAccessoryTexture(FName(item.gameId)))
                end)
                if ok then texture = icon end
            end
            if detail then
                local chosenPath = system:Conv_SoftObjectReferenceToString(texture or row.Icon):ToString()
                local basePath = system:Conv_SoftObjectReferenceToString(row.Icon):ToString()
                print(string.format("[PBZInventoryEditor] Accessory texture id=%s chosen=%s base=%s\n",
                    item.gameId, chosenPath, basePath))
            end
        end
        image:SetBrushFromSoftTexture(texture or row[spec.icon or "Icon"], true)
        return
    end
    local data = inventoryData()
    local row = data:FindRow(item.rowName)
    assert(row, "The selected inventory row is unavailable.")
    -- Petals without their own art borrow the parent flower icon.
    local source = item.iconRow and data:FindRow(item.iconRow) or row
    assert(source, "The icon source row is unavailable.")
    if item.hasIcon then image:SetBrushFromSoftTexture(source[item.iconField or "ItemIcon"], true) end
end
function Inventory.iconReady(image)
    return Inventory.valid(image.Brush.ResourceObject)
end

function Inventory.measureIcon(context, texture)
    local size = 96
    local library = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    assert(Inventory.valid(library), "Rendering library is unavailable.")
    local target = library:CreateRenderTarget2D(context.controller, size, size, 6,
        { R = 0, G = 0, B = 0, A = 0 }, false, false) -- RGBA16f preserves alpha.
    assert(Inventory.valid(target), "Cannot create icon sample target.")
    local ok, frame = pcall(function()
        local canvas, dimensions, draw = {}, {}, {}
        library:BeginDrawCanvasToRenderTarget(context.controller, target, canvas, dimensions, draw)
        -- UE4SS writes struct out parameters directly into the supplied table.
        local drawContext = draw.Context or draw
        local drew, reason = pcall(function()
            assert(Inventory.valid(canvas.Canvas), "Missing icon sample canvas.")
            canvas.Canvas:K2_DrawTexture(texture, { X = 0, Y = 0 }, { X = size, Y = size },
                { X = 0, Y = 0 }, { X = 1, Y = 1 }, { R = 1, G = 1, B = 1, A = 1 },
                5, 0, { X = 0, Y = 0 }) -- Alpha composite.
        end)
        library:EndDrawCanvasToRenderTarget(context.controller, drawContext)
        assert(drew, reason)
        local out = {}
        assert(library:ReadRenderTargetRaw(context.controller, target, out, false), "Icon readback failed.")
        local samples = out.OutLinearSamples or out
        local minX, minY, maxX, maxY = size, size, -1, -1
        local count, covered = 0, 0
        local function sample(pixel)
            if type(pixel.get) == 'function' then pixel = pixel:get() end
            local alpha = pixel.A
            assert(type(alpha) == 'number', 'Missing alpha in icon sample.')
            if alpha > 0.12 then
                local x, y = count % size, math.floor(count / size)
                minX, minY = math.min(minX, x), math.min(minY, y)
                maxX, maxY = math.max(maxX, x), math.max(maxY, y)
                covered = covered + 1
            end
            count = count + 1
        end
        if type(samples) == "table" then
            for _, pixel in ipairs(samples) do sample(pixel) end
        else
            samples:ForEach(function(_, pixel) sample(pixel) end)
        end
        assert(count == size * size, "Unexpected icon sample count.")
        if covered < 4 or covered == count then return nil end
        return View.iconFrame(minX, minY, maxX, maxY, size)
    end)
    library:ReleaseRenderTarget2D(target)
    assert(ok, frame)
    return frame
end
local function eachName(array, visit)
    if type(array) == "table" then
        for _, name in ipairs(array) do visit(name:get():ToString()) end
    else
        array:ForEach(function(_, name) visit(name:get():ToString()) end)
    end
end

local function nameSet(array, set)
    eachName(array, function(id) set[id] = true end)
    return set
end

-- GetLockedOutfits holds only outfits the game lets players earn, so paid outfits the account
-- does not own are never listed.
local function listedOutfits(context)
    local component = appearance(context)
    return nameSet(component:GetLockedOutfits(), nameSet(component:GetOwnedOutfits(), {}))
end

-- Adds the parent book and the game's page order, e.g. "Unsigned Letter · Book · Page 4".
local function labelBookPages(context, items, pagesByBook, language)
    local pageFormat = language:match("^vi") and "%s · Trang %d"
        or language:match("^zh") and "%s · 第%d页" or "%s · Page %d"
    local labeled = 0
    for bookId, pages in pairs(pagesByBook) do
        local ok, reason = pcall(function()
            local book = items[bookId]
            local title = book and book.nameResolved and book.name or bookId
            local position = 0
            eachName(context.backpack:GetOrderedPageIDsByBook(FName(bookId)), function(id)
                position = position + 1
                local page = pages[id]
                if page then
                    local label = string.format(pageFormat, title, position)
                    if page.nameResolved then label = page.name .. " · " .. label end
                    page.name, page.nameResolved, page.showInCatalog = label, true, true
                    page.searchName = Inventory.fold(label)
                    labeled = labeled + 1
                end
            end)
        end)
        if not ok then print("[PBZInventoryEditor] Page order unavailable for " .. bookId .. ": " .. tostring(reason) .. "\n") end
    end
    print(string.format("[PBZInventoryEditor] Book page labels=%d\n", labeled))
end

-- Names petals after their flower ("Petal · Flower · 2/4"); with verbose, also logs read-only collection progress.
local function labelFlowerPetals(context, rows, items, verbose)
    local labeled = 0
    for _, flower in ipairs(rows) do
        if flower.itemType == 4 then
            local ok, reason = pcall(function()
                local ordered, missing, owned = {}, {}, 0
                -- Some single-part flowers list themselves as their only petal.
                eachName(context.backpack:GetOrderedMemoryFlowerPetals(FName(flower.id)), function(id)
                    if id ~= flower.id then ordered[#ordered + 1] = id end
                end)
                if #ordered == 0 then return end
                for index, id in ipairs(ordered) do
                    local petal = items[id]
                    if petal then
                        local label = string.format("%s · %d/%d", flower.name, index, #ordered)
                        if petal.nameResolved then label = petal.name .. " · " .. label end
                        petal.name, petal.nameResolved, petal.showInCatalog = label, true, true
                        if not petal.hasIcon and flower.hasIcon then
                            petal.hasIcon, petal.iconField, petal.iconRow = true, flower.iconField, flower.rowName
                        end
                        petal.searchName = Inventory.fold(label)
                        labeled = labeled + 1
                    end
                    if verbose then
                        local count = Inventory.count(context, { id = id })
                        if count > 0 then owned = owned + 1 else missing[#missing + 1] = id end
                    end
                end
                if verbose then
                    print(string.format("[PBZInventoryEditor] Flower progress id=%s name=%s flower=%d petals=%d/%d missing=%s\n",
                        flower.id, flower.name, Inventory.count(context, flower), owned, #ordered,
                        #missing > 0 and table.concat(missing, ",") or "none"))
                end
            end)
            if not ok then print("[PBZInventoryEditor] Flower petals unavailable for " .. flower.id .. ": " .. tostring(reason) .. "\n") end
        end
    end
    print(string.format("[PBZInventoryEditor] Flower petal labels=%d\n", labeled))
end

-- Goods fall into the editor's item sub-tabs by the game's own ID prefixes and ItemType.
-- Books/letters (1-3) and memory flowers/petals (4-5) are already typed by the game;
-- TU_* are soul-temper materials and the *_Material prefixes are upgrade materials.
local ITEM_CATEGORY_PREFIXES = {
    { "^Weapon_Material", "upgrade" },
    { "^Medi_Material", "upgrade" },
    { "^Ac_Material", "upgrade" },
    { "^Shaqi_Material", "upgrade" },
    { "^Accessory_Material", "upgrade" },
    { "^TU_", "soul" },
}
local function itemCategory(itemType, id)
    if itemType == 1 or itemType == 2 or itemType == 3 then return "book" end
    if itemType == 4 or itemType == 5 then return "flower" end
    for _, rule in ipairs(ITEM_CATEGORY_PREFIXES) do
        if id:find(rule[1]) then return rule[2] end
    end
    return "other"
end

local catalogLogged = {}
function Inventory.catalog(context)
    Inventory.assertCurrent(context)
    local data = inventoryData()
    local rowStruct = data:GetRowStruct()
    assert(Inventory.valid(rowStruct) and rowStruct:GetFullName():find("PBZItemDataStruct", 1, true),
        "Inventory table layout is not supported.")
    local rows, seen, hidden, unnamed = {}, {}, 0, 0
    local categoryCounts, categorySamples = {}, {}
    local pagesByBook = {}
    local system = kismetSystem()
    local language = Inventory.language(context):lower()
    local verbose = not catalogLogged[language]
    local unnamedLabel = language:match("^vi") and "Chưa có tên" or language:match("^zh") and "名称缺失" or "Name unavailable"
    data:ForEachRow(function(rowName, row)
        local id = row.ItemId:ToString()
        assert(id ~= "" and id ~= "None" and not seen[id],
            "Missing or duplicate inventory identity in catalog row " .. tostring(rowName) .. ": " .. id)
        local name = displayName(context.pipeline, row, id)
        local itemType = tonumber(row.ItemType)
        -- Book pages (including letters) often leave ItemName empty; the page title shown in game is Subhead.
        local story = View.isStory({ itemType = itemType })
        if story and not name then name = displayName(context.pipeline, { ItemName = row.Subhead }, id) end
        local iconField
        for _, field in ipairs(story and { "ItemIcon", "HighPrecisionTexture", "WhiteIcon" } or { "ItemIcon" }) do
            local path = system:Conv_SoftObjectReferenceToString(row[field]):ToString()
            if path ~= "" and path ~= "None" then iconField = field; break end
        end
        local hasIcon = iconField ~= nil
        local item = {
            id = id,
            rowName = rowName,
            name = name or (unnamedLabel .. " · " .. id),
            nameResolved = name ~= nil,
            hasIcon = hasIcon, iconField = iconField,
            -- Cut-content rows keep an icon but have no localized name; the game never grants
            -- them and they only clutter the catalog, so leave them out of the list.
            showInCatalog = name ~= nil,
            itemType = itemType,
            category = itemCategory(itemType, id),
        }
        seen[id] = item
        local category = item.category
        categoryCounts[category] = (categoryCounts[category] or 0) + 1
        if category == "upgrade" or category == "soul" then
            local samples = categorySamples[category]
            if not samples then samples = {}; categorySamples[category] = samples end
            if #samples < 6 then samples[#samples + 1] = id end
        end
        if itemType == 2 then
            local book = row.IntegrationItemID:ToString()
            if book ~= "" and book ~= "None" then
                pagesByBook[book] = pagesByBook[book] or {}
                pagesByBook[book][id] = item
            end
        end
        if not name then
            unnamed = unnamed + 1
            if verbose then
                print(string.format("[PBZInventoryEditor] Cut item hidden id=%s row=%s type=%s icon=%s\n",
                    id, tostring(rowName), tostring(itemType), tostring(hasIcon)))
            end
        end
        if not item.showInCatalog then hidden = hidden + 1 end
        item.searchName, item.searchId = Inventory.fold(item.name), Inventory.fold(item.id)
        rows[#rows + 1] = item
    end)
    assert(#rows > 0, "The inventory catalog is empty.")
    labelBookPages(context, seen, pagesByBook, language)
    labelFlowerPetals(context, rows, seen, verbose)
    print(string.format("[PBZInventoryEditor] Item categories upgrade=%d soul=%d book=%d flower=%d other=%d samples upgrade=%s soul=%s\n",
        categoryCounts.upgrade or 0, categoryCounts.soul or 0, categoryCounts.book or 0,
        categoryCounts.flower or 0, categoryCounts.other or 0,
        table.concat(categorySamples.upgrade or {}, ","), table.concat(categorySamples.soul or {}, ",")))
    assert(not seen[DUST_ID], "Reserved currency identity conflicts with the game catalog.")
    local config = StaticFindObject("/Game/PBZContent/DataTable/DA_Inventorydata.DA_Inventorydata")
    local dustName = Inventory.valid(config) and displayName(context.pipeline, { ItemName = config.DustText }, DUST_ID)
    dustName = dustName or (language:match("^vi") and "Bụi Tàn Dư" or "Remnant Dust")
    rows[#rows + 1] = {
        id = DUST_ID, kind = "dust", name = dustName, hasIcon = true, showInCatalog = true,
        category = "upgrade",
        searchName = Inventory.fold(dustName .. " Remnant Dust Bụi Tàn Dư"),
        searchId = Inventory.fold(DUST_ID),
    }
    local starters = {}
    for group, spec in pairs(EQUIPMENT) do
        local entries = {}
        local ids = {}
        local scanned, differentId, missingName, missingIcon, fallbacks = 0, 0, 0, 0, 0
        local ok, reason = pcall(function()
            local outfits = group == "outfit" and listedOutfits(context)
            equipmentTable(spec):ForEachRow(function(rowName, row)
                scanned = scanned + 1
                local rowKey = tostring(rowName)
                local gameId = row.ItemId:ToString()
                if outfits and (tonumber(row.AppearanceType) ~= OUTFIT_TYPE or not outfits[gameId]) then return end
                if gameId ~= rowKey then differentId = differentId + 1 end
                if rowKey == "" or rowKey == "None" or gameId == "" or gameId == "None" then return end
                -- This internal weapon can be granted but cannot be used when equipped.
                if group == "weapon" and gameId == "ZhuGuangBaoQi" then return end
                -- Long and Tang carry the playable forms; the separate rows are placeholder or prologue variants.
                if group == "weapon" and (gameId == "XieHuo" or gameId == "HeiMoShang") then return end
                -- Keep the other HuoLiuXing row and derive Abyssal Bell from Puppeteer's Bell.
                if group == "shaqi" and (rowKey == "火流星" or rowKey == "血色铃铛") then return end
                -- User-requested cut content: main weapon MoQie, shaqi weapons BaWangLianQiu / MoShou.
                if group == "weapon" and gameId == "MoQie" then return end
                if group == "shaqi" and (gameId == "BaWangLianQiu" or gameId == "MoShou") then return end
                local id = "PBZInventoryEditor." .. group .. "." .. rowKey
                assert(not ids[id] and not seen[id], "Duplicate equipment identity: " .. id)
                ids[id] = true
                local name = displayName(context.pipeline, { ItemName = row[spec.name] }, rowKey)
                if not name then
                    -- Some game builds keep these names in a string table the resolvers cannot read.
                    local nativeOk, native = pcall(function() return row[spec.name]:ToString() end)
                    if nativeOk then name = View.nameCandidate(native, rowKey, row[spec.name].Key:ToString()) end
                end
                local nameResolved = name ~= nil
                local usedFallback = false
                if not name then
                    -- Never hide a row when only its localization key is unreadable: the row
                    -- authoring name is the game own label and is always usable.
                    name, usedFallback = rowKey, true
                    missingName = missingName + 1
                    fallbacks = fallbacks + 1
                end
                -- Cut-content accessories surface as internal codes (e.g. "ActHit") when no
                -- localized name exists; hide those instead of showing an unreadable name.
                if group == "accessory" and usedFallback and not name:find("[\128-\255]") then
                    if verbose then
                        print(string.format("[PBZInventoryEditor] Accessory excluded (cut content) row=%s id=%s\n", rowKey, gameId))
                    end
                    return
                end
                local iconPath = system:Conv_SoftObjectReferenceToString(row[spec.icon or "Icon"]):ToString()
                local hasIcon = iconPath ~= "" and iconPath ~= "None"
                if not hasIcon then missingIcon = missingIcon + 1 end
                if not hasIcon then
                    if verbose and group == "weapon" then
                        print(string.format("[PBZInventoryEditor] Main weapon excluded row=%s itemId=%s nameKey=%s resolved=%s fallback=%s hasIcon=%s\n",
                            rowKey, gameId, row[spec.name].Key:ToString(), tostring(nameResolved), tostring(usedFallback), tostring(hasIcon)))
                    end
                    return
                end
                entries[#entries + 1] = {
                    id = id, gameId = gameId, rowName = rowName, equipment = group, name = name, hasIcon = true,
                    searchName = Inventory.fold(name .. " " .. spec.search), searchId = Inventory.fold(gameId .. " " .. rowKey),
                }
            end)
        end)
        if ok then
            for _, item in ipairs(entries) do
                local family, priority
                if spec.normal ~= nil then family, priority = starterWeapon(tostring(item.rowName)) end
                if family then
                    item.starterWeapon = true
                    local best = starters[family]
                    if not best or priority < best.priority or (priority == best.priority and item.id < best.item.id) then
                        starters[family] = { item = item, priority = priority }
                    end
                else
                    rows[#rows + 1] = item
                end
            end
            print(string.format("[PBZInventoryEditor] Equipment catalog %s: %d/%d entries, different ItemId=%d, missing name=%d (fallback names=%d), missing icon=%d\n",
                group, #entries, scanned, differentId, missingName, fallbacks, missingIcon))
        else
            print("[PBZInventoryEditor] Equipment catalog unavailable " .. group .. ": " .. tostring(reason) .. "\n")
        end
    end
    for _, starter in pairs(starters) do rows[#rows + 1] = starter.item end
    local soulLabel = ({ vi = "Luyện Hồn", zh = "铸魂" })[View.editorLanguage(Inventory.language(context))] or "Soul Temper"
    for index = 1, #rows do
        local base = rows[index]
        local fallback = base.equipment == "weapon" and SOUL_PREVIEW_NAMES[base.gameId]
        local soul
        if base.equipment == "weapon" or base.equipment == "shaqi" then
            local row = equipmentTable(EQUIPMENT[base.equipment]):FindRow(base.rowName)
            if row then soul = soulData(row, base.equipment) end
        end
        if soul and hasSoulData(soul, base.equipment) then
            local textId = soul.SnapSoulTextID:ToString()
            local name
            if textId ~= "" and textId ~= "None" then
                local localized = context.backpack:GetSnapSoulTextData(FName(textId))
                name = displayName(context.pipeline, { ItemName = localized.SnapSoulName }, textId)
            end
            name = name or displayName(context.pipeline, { ItemName = soul.WeaponSnapSoulName }, base.gameId) or fallback
            if not name or name == base.name then name = base.name .. " · " .. soulLabel end
            rows[#rows + 1] = {
                id = base.id .. ".SoulPreview", gameId = base.gameId, rowName = base.rowName, equipment = base.equipment,
                name = name, baseName = base.name, soulPreview = true, hasIcon = true,
                searchName = Inventory.fold(name .. " " .. (fallback or soulLabel) .. " " .. base.name), searchId = base.searchId,
            }
            if verbose then
                print(string.format("[PBZInventoryEditor] Soul Temper preview base=%s textId=%s name=%s\n",
                    base.gameId, textId, name))
            end
        end
    end
    for _, item in ipairs(rows) do
        if verbose and item.equipment == "weapon" then
            print(string.format("[PBZInventoryEditor] Main weapon visible row=%s itemId=%s name=%s\n",
                tostring(item.rowName), item.gameId, item.name))
        end
    end
    print(string.format("[PBZInventoryEditor] Catalog total=%d hidden=%d unresolved=%d\n", #rows, hidden, unnamed))
    catalogLogged[language] = true
    table.sort(rows, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end)
    return rows
end

function Inventory.count(context, item)
    Inventory.assertCurrent(context)
    if item.equipment then
        local id = FName(item.gameId)
        local owned
        if item.soulPreview then
            owned = context.backpack:IsWeaponSnapSouled(id, EQUIPMENT[item.equipment].normal)
        elseif item.equipment == "accessory" then
            owned = context.backpack.Accessories:Contains(id)
        elseif item.equipment == "medicine" then
            owned = context.backpack.MedicineInfos:Contains(id)
        elseif item.equipment == "outfit" then
            owned = appearance(context):IsOutfitOwned(id)
        else
            owned = context.backpack:HasWeapon(id, EQUIPMENT[item.equipment].normal)
        end
        assert(type(owned) == "boolean", "Unexpected equipment ownership result.")
        return owned and 1 or 0
    end
    if item.kind == "dust" then
        assert(context.controller.Pawn:GetAddress() == context.pawn:GetAddress(), "Player changed. Reopen the editor.")
        local library = dustApi()
        local value = library:GetCurrentDust(context.controller)
        local playerValue = context.pawn:GetCurrentDust()
        assert(type(value) == "number" and value == playerValue and value >= 0
            and value <= 2147483647 and value == math.floor(value), "Dust getters disagree or returned an invalid count.")
        return value, nil
    end
    local current, maximum = {}, {}
    context.backpack:GetItemNumInfo(FName(item.id), current, maximum)
    assert(type(current.CurrentNum) == "number" and type(maximum.MaxNum) == "number",
        "Unexpected GetItemNumInfo output layout; writes are unavailable.")
    return current.CurrentNum, maximum.MaxNum
end

function Inventory.weaponMaxLevel(context, item)
    Inventory.assertCurrent(context)
    local spec = EQUIPMENT[item.equipment]
    if not spec or spec.normal == nil then return nil end
    local maximum = context.backpack:GetWeaponMaxLevel(FName(item.gameId), spec.normal)
    assert(type(maximum) == "number" and maximum % 1 == 0 and maximum >= 1, "Weapon level limit is unavailable.")
    return maximum
end

function Inventory.weaponDuplicate(context, item)
    Inventory.assertCurrent(context)
    if item.soulPreview or item.starterWeapon or (item.equipment ~= "weapon" and item.equipment ~= "shaqi") then return nil end
    if Inventory.count(context, item) ~= 1 then return nil end
    local infos = item.equipment == "weapon" and context.backpack.MainWeaponInfos or context.backpack.ShaqiWeaponInfos
    local found
    infos:ForEach(function(key, value)
        if key:get():ToString() == item.gameId then found = value:get() end
    end)
    assert(Inventory.valid(found), "Owned weapon data is unavailable.")
    local maximum = Inventory.weaponMaxLevel(context, item)
    local row = equipmentTable(EQUIPMENT[item.equipment]):FindRow(item.rowName)
    assert(row and row.ItemId:ToString() == item.gameId, "Weapon row changed.")
    local levels = item.equipment == "weapon" and row.WeaponUpLevelDatas or row.ShaChiWeaponUpLevelData
    local upgrade, reason = Policy.weaponDuplicate(found.ReincarnationCount, maximum, levels:GetArrayNum() + 1)
    return upgrade, reason, found
end

local function readInteger(object, field)
    local ok, value = pcall(function() return object[field] end)
    if ok and type(value) == "number" and value % 1 == 0 then return value end
    return nil
end

Inventory.requiredReincarnation = Policy.requiredReincarnation

-- Repairs every owned main/Phantom weapon whose counter no longer supports its level.
-- Returns the number of repaired weapons; only inconsistent entries are written.
function Inventory.repairWeaponReincarnation(backpack)
    local repaired = 0
    for _, kind in ipairs({ "MainWeaponInfos", "ShaqiWeaponInfos" }) do
        local map = backpack[kind]
        if map then
            map:ForEach(function(key, value)
                local info = value:get()
                if info == nil then return end
                local id = key:get():ToString()
                local field = kind == "MainWeaponInfos" and "WeaponLevel" or "ShaChiWeaponLevel"
                local level = readInteger(info, field)
                local copies = readInteger(info, "ReincarnationCount")
                local required = Inventory.requiredReincarnation(level)
                if required and copies and copies < required then
                    info.ReincarnationCount = required
                    pcall(function() info.bDirty = true end)
                    if readInteger(info, "ReincarnationCount") == required then
                        repaired = repaired + 1
                        print(string.format("[PBZInventoryEditor] Reincarnation repaired id=%s level=%d copies=%d->%d\n",
                            id, level, copies, required))
                    else
                        print("[PBZInventoryEditor] Reincarnation repair failed id=" .. tostring(id) .. "\n")
                    end
                end
            end)
        end
    end
    return repaired
end

local function readNumber(value)
    if type(value) == "number" then return value end
    if value == nil then return nil end
    local ok, result = pcall(function() return tonumber(value:get()) end)
    if ok and result ~= nil then return result end
    local converted, number = pcall(function() return tonumber(tostring(value)) end)
    return converted and number or nil
end

local function nameText(value)
    if type(value) == "string" then return value end
    if value == nil then return nil end
    local ok, result = pcall(function() return value:get():ToString() end)
    if ok and type(result) == "string" then return result end
    local direct, text = pcall(function() return value:ToString() end)
    return direct and type(text) == "string" and text or nil
end

-- UFunction struct results expose fields directly; table-like params also answer :get().
local function structField(value, name)
    local ok, result = pcall(function() return value[name] end)
    if ok and result ~= nil then return result end
    local got, inner = pcall(function() return value:get() end)
    if got and type(inner) == "table" then return inner[name] end
    return nil
end

local function addItemCost(target, id, count)
    if type(id) ~= "string" or id == "" or id == "None" then return false end
    local number = tonumber(count)
    if not number or number % 1 ~= 0 or number <= 0 then return false end
    target[id] = (target[id] or 0) + number
    return true
end

-- NeedItems has been a TMap<FName, int32> in every build inspected so far; tolerate a plain
-- table or an array of item-count structs instead of silently dropping part of the refund.
local function collectItemCosts(target, value)
    if value == nil then return 0, 0 end
    local expected
    local sized, length = pcall(function() return #value end)
    if sized and type(length) == "number" then expected = length end
    local added = 0
    pcall(function()
        value:ForEach(function(key, entry)
            if type(key) == "number" then
                local id = structField(entry, "ItemID") or structField(entry, "ItemId")
                    or structField(entry, "ID") or structField(entry, "Id")
                local count = structField(entry, "Count") or structField(entry, "Num") or structField(entry, "Amount")
                if id ~= nil and count ~= nil and addItemCost(target, nameText(id), readNumber(count)) then
                    added = added + 1
                end
            elseif addItemCost(target, nameText(key), readNumber(entry)) then
                added = added + 1
            end
        end)
    end)
    if added > 0 then return added, expected end
    if type(value) == "table" then
        for key, entry in pairs(value) do
            if addItemCost(target, nameText(key), readNumber(entry)) then
                added = added + 1
            end
        end
    end
    return added, expected
end

local function accessoryInfo(context, item)
    local found
    context.backpack.Accessories:ForEach(function(key, value)
        if key:get():ToString() == item.gameId then found = value:get() end
    end)
    return found
end

local function countKeys(map)
    local count = 0
    for _ in pairs(map) do count = count + 1 end
    return count
end

function Inventory.accessoryMaxRefine(context, item)
    Inventory.assertCurrent(context)
    local maximum = context.backpack:GetAccessoryMaxRefineLevel(FName(item.gameId))
    assert(type(maximum) == "number" and maximum % 1 == 0 and maximum >= 0, "Accessory refine limit is unavailable.")
    return maximum
end

function Inventory.accessoryDuplicate(context, item)
    Inventory.assertCurrent(context)
    if item.equipment ~= "accessory" or Inventory.count(context, item) ~= 1 then return nil end
    local found = accessoryInfo(context, item)
    assert(Inventory.valid(found), "Owned accessory data is unavailable.")
    local copies = readInteger(found, "ReincarnationCount")
    local current = readInteger(found, "CurrentLevel")
    assert(copies and copies >= 0, "Accessory cycle counter is unavailable.")
    assert(current and current >= 0, "Accessory refine level is unavailable.")
    local row = equipmentTable(EQUIPMENT.accessory):FindRow(item.rowName)
    assert(row and row.ItemId:ToString() == item.gameId, "Accessory row changed.")
    local baseMax, highCycle = row.MaxRefineLevel, row.HighCycleAccessoryLevelDatas:GetArrayNum()
    local maximum = Inventory.accessoryMaxRefine(context, item)
    local upgrade, reason = Policy.accessoryDuplicate(copies, maximum, current, baseMax, highCycle)
    return upgrade, reason, found
end

function Inventory.duplicate(context, item)
    if item.equipment == "accessory" then return Inventory.accessoryDuplicate(context, item) end
    return Inventory.weaponDuplicate(context, item)
end

local function applyAccessoryDuplicate(context, item, plan)
    local before, reason, info = Inventory.accessoryDuplicate(context, item)
    assert(before and before.before == plan.duplicate.before and before.maximumBefore == plan.duplicate.maximumBefore
        and before.current == plan.duplicate.current, reason or "Accessory changed. Select it again.")
    -- Native pickup assigns this counter from the cycle; change only this accessory's counter (AcquiredCycle untouched).
    info.ReincarnationCount = before.target
    local checked, actual = pcall(function()
        assert(readInteger(info, "ReincarnationCount") == before.target, "Accessory counter did not store.")
        assert(readInteger(info, "CurrentLevel") == before.current, "Accessory refine level changed unexpectedly.")
        return Inventory.accessoryMaxRefine(context, item)
    end)
    if not checked or actual ~= before.maximumTarget then
        info.ReincarnationCount = before.before
        print(string.format("[PBZInventoryEditor] Accessory duplicate rejected id=%s copies=%d->%d maximum=%d->%s expected=%d refine=%d\n",
            item.gameId, before.before, before.target, before.maximumBefore, tostring(actual), before.maximumTarget, before.current))
        error("The game did not confirm the refine limit increase. Accessory counter restored.")
    end
    print(string.format("[PBZInventoryEditor] Accessory duplicate confirmed id=%s copies=%d->%d maximum=%d->%d refine=%d\n",
        item.gameId, before.before, before.target, before.maximumBefore, actual, before.current))
    return actual
end

function Inventory.accessoryLevel(context, item)
    Inventory.assertCurrent(context)
    if item.equipment ~= "accessory" or Inventory.count(context, item) ~= 1 then return nil end
    local info = accessoryInfo(context, item)
    assert(Inventory.valid(info), "Owned accessory data is unavailable.")
    return readInteger(info, "CurrentLevel")
end

-- Native GetAccessoryLevelData returns the polish cost of one level (NeedDust, NeedItems):
-- the same entries the upgrade screen charges. Levels 1..CurrentLevel are therefore exactly
-- what the player spent, including high-cycle levels granted by duplicates.
function Inventory.accessoryRefundPlan(context, item)
    Inventory.assertCurrent(context)
    assert(item.equipment == "accessory", "Not an accessory.")
    assert(Inventory.count(context, item) == 1, "This accessory is not owned.")
    local info = accessoryInfo(context, item)
    assert(Inventory.valid(info), "Owned accessory data is unavailable.")
    local level = readInteger(info, "CurrentLevel")
    assert(level and level >= 0, "Accessory refine level is unavailable.")
    assert(level <= 64, "Accessory refine level is implausible; nothing was changed.")
    local plan = { level = level, dust = 0, items = {} }
    if level == 0 then return plan end
    for index = 1, level do
        local called, data = pcall(function()
            return context.backpack:GetAccessoryLevelData(FName(item.gameId), index)
        end)
        assert(called, "GetAccessoryLevelData failed for level " .. index .. ": " .. tostring(data))
        assert(data ~= nil, "Refine cost data is unavailable for level " .. index .. ".")
        local dust = readNumber(structField(data, "NeedDust") or structField(data, "ConsumeDust"))
        assert(dust and dust >= 0 and dust % 1 == 0, "Refine Dust cost is unavailable for level " .. index .. ".")
        plan.dust = plan.dust + dust
        local items = structField(data, "NeedItems") or structField(data, "ConsumeMaterials")
        local parsed, expected = collectItemCosts(plan.items, items)
        assert(expected == nil or parsed >= expected,
            "Refund materials are unreadable for level " .. index .. ". Nothing was changed.")
        assert(items == nil or expected ~= nil or parsed > 0,
            "Refund materials are unreadable for level " .. index .. ". Nothing was changed.")
        print(string.format("[PBZInventoryEditor] Refine cost id=%s level=%d dust=%d items=%d/%s\n",
            item.gameId, index, dust, parsed, expected ~= nil and tostring(expected) or "?"))
    end
    assert(plan.dust <= 2147483647, "Refunded Dust exceeds the signed int32 range.")
    assert(plan.dust > 0 or next(plan.items) ~= nil,
        "The game returned an empty polish cost; nothing was changed.")
    plan.dustBefore = Inventory.count(context, DUST_ITEM)
    plan.itemsBefore = {}
    for id, count in pairs(plan.items) do
        assert(count <= 2147483647, "Refunded material quantity exceeds the signed int32 range.")
        plan.itemsBefore[id] = Inventory.count(context, { id = id })
    end
    print(string.format("[PBZInventoryEditor] Refund plan id=%s level=%d dust=%d materials=%d beforeDust=%d\n",
        item.gameId, level, plan.dust, countKeys(plan.items), plan.dustBefore))
    return plan
end

-- Resets the stored level first and verifies it, so a failed refund can never be kept as a free
-- level reset to replay. Refunds use the same native entry points as normal item additions.
function Inventory.applyAccessoryRefund(context, item, plan)
    Inventory.assertCurrent(context)
    assert(item.equipment == "accessory" and plan.level > 0, "Nothing to revert.")
    local info = accessoryInfo(context, item)
    assert(Inventory.valid(info), "Owned accessory data is unavailable.")
    assert(readInteger(info, "CurrentLevel") == plan.level, "The accessory changed. Select it again.")
    info.CurrentLevel = 0
    local stored = readInteger(info, "CurrentLevel")
    if stored ~= 0 then
        info.CurrentLevel = plan.level
        error("The game did not confirm the accessory level reset. Level restored.")
    end
    local failed = 0
    if plan.dust > 0 then
        local ok, reason = pcall(function() context.backpack:AddDustNum(plan.dust) end)
        if not ok then failed = failed + 1; print("[PBZInventoryEditor] Dust refund failed: " .. tostring(reason) .. "\n") end
    end
    for id, count in pairs(plan.items) do
        local ok, reason = pcall(function() context.backpack:AddPropsToBackPack(count, FName(id), false) end)
        if not ok then failed = failed + 1; print("[PBZInventoryEditor] Material refund failed id=" .. id .. ": " .. tostring(reason) .. "\n") end
    end
    print(string.format("[PBZInventoryEditor] Accessory reverted id=%s level=%d->0 dust=%d materials=%d failed=%d\n",
        item.gameId, plan.level, plan.dust, countKeys(plan.items), failed))
    return plan, failed
end

function Inventory.finishWeaponClaim(context, item, target)
    Inventory.assertCurrent(context)
    assert(Inventory.count(context, item) == 1, "Weapon ownership could not be verified.")
    local spec = EQUIPMENT[item.equipment]
    local id = FName(item.gameId)
    local level = context.backpack:GetWeaponLevel(id, spec.normal)
    assert(type(level) == "number" and level % 1 == 0 and level >= 1, "Current weapon level is unavailable.")
    assert(level <= target and target <= Inventory.weaponMaxLevel(context, item), "Requested weapon level is no longer available.")
    if level < target then
        context.backpack:UpgradeWeapon(id, spec.normal, target - level)
    end
    level = context.backpack:GetWeaponLevel(id, spec.normal)
    assert(level == target, "The game did not confirm the requested weapon level.")
    return level
end

function Inventory.canTemperPreview(context, item)
    Inventory.assertCurrent(context)
    if not item.soulPreview then return false end
    local spec = EQUIPMENT[item.equipment]
    if not spec or spec.normal == nil or context.backpack:HasWeapon(FName(item.gameId), spec.normal) ~= true then
        return false
    end
    local row = equipmentTable(spec):FindRow(item.rowName)
    return row ~= nil and row.ItemId:ToString() == item.gameId and hasSoulData(soulData(row, item.equipment), item.equipment)
end

local function storyTagPresent(context, tag)
    local present = context.pipeline:HasTagWithOutSource({ TagName = FName(tag) })
    assert(type(present) == "boolean", "Story tag status is unavailable.")
    return present
end

local STORY_REASONS = {
    unsupported = "This item type is currently read-only.",
    owned = "This story item is already owned.",
    world = "This item starts a quest where it is found. Pick it up in the world.",
    flow = "This item carries its own story sequence. Pick it up in the world.",
    book = "Obtain the book first.",
    petals = "Claim its petals instead; the game composes the flower.",
}
Inventory.STORY_REASONS = STORY_REASONS
local lastStoryState = {}

-- Reads the row each time so the plan reflects current ownership and tags; returns plan or nil, reason code.
-- quiet skips the state log, for catalog cards that only need the lock reason.
function Inventory.storyPlan(context, item, quiet)
    Inventory.assertCurrent(context)
    assert(View.isStory(item), "Not a story item.")
    local data = inventoryData()
    local row = data:FindRow(item.rowName)
    assert(row and row.ItemId:ToString() == item.id and tonumber(row.ItemType) == item.itemType,
        "Story item row could not be verified.")
    local system = kismetSystem()
    local flow = system:Conv_SoftObjectReferenceToString(row.RunFlowAsset):ToString()
    local groups = 0
    row.DialogueGroupIDs:ForEach(function() groups = groups + 1 end)
    local tag = row.AddTagWhenHas.TagName:ToString()
    if tag == "" or tag == "None" then tag = nil end
    local parent = row.IntegrationItemID:ToString()
    if parent == "None" then parent = "" end
    local parentOwned = false
    if item.itemType == 2 and parent ~= "" then
        eachName(context.backpack:GetAllOwnedBookIDs(), function(id) if id == parent then parentOwned = true end end)
    end
    local petals = 0
    if item.itemType == 4 then
        eachName(context.backpack:GetOrderedMemoryFlowerPetals(FName(item.id)), function(id)
            if id ~= item.id then petals = petals + 1 end
        end)
    end
    local state = {
        id = item.id, itemType = item.itemType, current = Inventory.count(context, item), petals = petals,
        hasFlow = flow ~= "" and flow ~= "None", dialogueGroups = groups, parentOwned = parentOwned,
        tag = tag, tagPresent = tag and storyTagPresent(context, tag) or false,
        showSubsequent = row.bShowUIOnSubsequentGet == true,
    }
    local plan, reason = Policy.storyClaim(state)
    -- Detail, prepare and apply each re-read the row; log only when the observed state changes.
    local line = string.format("[PBZInventoryEditor] Story state id=%s type=%d current=%d parent=%s parentOwned=%s tag=%s tagPresent=%s dialogueGroups=%d petals=%d flow=%s showSubsequent=%s result=%s\n",
        item.id, item.itemType, state.current, parent == "" and "None" or parent, tostring(parentOwned), tag or "None",
        tostring(state.tagPresent), groups, petals, state.hasFlow and flow or "None", tostring(state.showSubsequent), plan and "claimable" or reason)
    if not quiet and lastStoryState[item.id] ~= line then
        lastStoryState[item.id] = line
        print(line)
    end
    if plan then
        plan.parent = parent
        if item.itemType == 5 and parent ~= "" then plan.parentBefore = Inventory.count(context, { id = parent }) end
    end
    return plan, reason
end

function Inventory.singleCopyPlan(context, item)
    assert(View.isStory(item), "Not a story item.")
    return Policy.singleCopy(item.itemType, (Inventory.count(context, item)))
end

-- Every listed story item owned more than once, as { item, plan } entries in catalog order.
function Inventory.extraCopies(context, rows)
    local result, seen = {}, {}
    for _, item in ipairs(rows) do
        if View.isStory(item) and item.showInCatalog ~= false and not seen[item.id] then
            seen[item.id] = true
            local plan = Inventory.singleCopyPlan(context, item)
            if plan then result[#result + 1] = { item = item, plan = plan } end
        end
    end
    return result
end

-- Native RemovePropsFromBackPack only lowers the count and broadcasts the change. It leaves story tags and
-- attributes alone, so effects that already stacked are not taken back.
function Inventory.keepSingleCopy(context, item, plan)
    local row = inventoryData():FindRow(item.rowName)
    assert(row and row.ItemId:ToString() == item.id and tonumber(row.ItemType) == item.itemType,
        "Story item row could not be verified.")
    local fresh = Inventory.singleCopyPlan(context, item)
    assert(fresh and fresh.before == plan.before, "The inventory changed. Select the item again.")
    context.backpack:RemovePropsFromBackPack(-fresh.delta, FName(item.id), true)
    local actual = Inventory.count(context, item)
    print(string.format("[PBZInventoryEditor] Extra copies removed id=%s type=%d before=%d actual=%d\n",
        item.id, item.itemType, fresh.before, actual))
    assert(actual == fresh.target, "The game did not report one copy. Stop and inspect the log; do not repeat blindly.")
    return actual
end

-- Native AddPropsToBackPack appends to DisplayItemData and AddTagsAtCloseUI; the pickup close handler
-- applies AddTagsAtCloseUI through AddTags and empties both. queued is nil when the container is unreadable.
function Inventory.pickupState(context, tag)
    Inventory.assertCurrent(context)
    local backpack = context.backpack
    local state = { show = backpack.bShowPickItemWidget == true }
    local ok, active = pcall(function() return backpack:IsActivatePickupWidget() end)
    state.active = ok and active == true
    ok, state.display = pcall(function() return backpack.DisplayItemData:GetArrayNum() end)
    if not ok then state.display = nil end
    if tag then
        local read, queued = pcall(function()
            local found = false
            backpack.AddTagsAtCloseUI.GameplayTags:ForEach(function(_, entry)
                if entry:get().TagName:ToString() == tag then found = true end
            end)
            return found
        end)
        if read then state.queued = queued end
    end
    state.open = state.show or state.active or (state.display or 0) > 0
    return state
end

-- Returns "done", "wait" or "applied". The tag is added only after the item reads back as owned.
function Inventory.storyTagStep(context, plan, pickupClosed)
    Inventory.assertCurrent(context)
    if not plan.tag then return "done" end
    local action = Policy.storyTagAction(plan, storyTagPresent(context, plan.tag), pickupClosed)
    if action ~= "apply" then return action end
    context.pipeline:AddTagsByString(plan.tag)
    assert(storyTagPresent(context, plan.tag), "The game did not confirm the story tag. Do not retry.")
    return "applied"
end

local function fragmentComposition(context, item, plan)
    local output = Policy.fragmentOutput(item.id)
    if not output or plan.delta <= 0 then return nil end
    local recipe
    context.backpack.CraftingRecipes:ForEach(function(key, value)
        if key:get():ToString() == output then recipe = value:get() end
    end)
    assert(recipe and recipe.OutputItemID:ToString() == output and recipe.bAutoCompose == true,
        "Automatic fragment recipe is unavailable.")
    local required, ingredients = nil, 0
    recipe.RequiredMaterials:ForEach(function(key, value)
        ingredients = ingredients + 1
        if key:get():ToString() == item.id then required = value:get() end
    end)
    assert(ingredients == 1 and required, "Unsupported fragment recipe ingredients.")
    local before, acquired = Inventory.count(context, { id = output })
    local composition, reason = Policy.compose(plan.target, required, before, recipe.OutputItemCount)
    assert(composition, reason)
    composition.output, composition.acquired = output, acquired
    return composition
end

function Inventory.prepare(context, item, text, mode)
    Inventory.assertCurrent(context)
    assert(not item.starterWeapon, "This weapon is available from the start.")
    assert(View.isEditable(item), "This editor does not support adding this item type.")
    if View.isStory(item) then
        assert(mode == nil or mode == "add", "Story items are claimed one at a time.")
        local plan, reason = Inventory.storyPlan(context, item)
        assert(plan, STORY_REASONS[reason] or reason)
        plan.story, plan.kind, plan.input, plan.mode = true, item.kind, text, mode
        plan.world = context.world:GetAddress()
        return plan
    end
    if item.soulPreview then
        assert(Inventory.canTemperPreview(context, item), "Own the base weapon before Soul Tempering.")
    end
    local current, acquiredAmount = Inventory.count(context, item)
    local weaponLevel, duplicate
    local input = text
    if item.equipment then
        if current == 1 then
            local reason
            duplicate, reason = Inventory.duplicate(context, item)
            assert(duplicate, reason or "This equipment is already owned.")
        end
        local spec = EQUIPMENT[item.equipment]
        local row = equipmentTable(spec):FindRow(item.rowName)
        assert(row, "Equipment row is unavailable.")
        assert(row.ItemId:ToString() == item.gameId, "Equipment ID changed. Reopen the editor.")
        if item.equipment == "outfit" then
            assert(nameSet(appearance(context):GetLockedOutfits(), {})[item.gameId], "The game does not allow this outfit to be unlocked.")
        else
            local key = row[spec.name].Key:ToString()
            local resolved = context.backpack[spec.lookup](context.backpack, FName(item.gameId))
            local resolvedKey = resolved[spec.name].Key:ToString()
            local resolvedId = resolved.ItemId:ToString()
            if key == "" or key == "None" or resolvedKey ~= key or resolvedId ~= item.gameId then
                print(string.format("[PBZInventoryEditor] Equipment lookup mismatch group=%s row=%s itemId=%s expectedKey=%s actualKey=%s actualItemId=%s\n",
                    item.equipment, tostring(item.rowName), item.gameId, key, resolvedKey, resolvedId))
                error("The game did not resolve the selected equipment ID.")
            end
        end
        local maximum = not duplicate and not item.soulPreview and Inventory.weaponMaxLevel(context, item)
        if maximum then
            local requested, reason = Policy.add(0, text)
            assert(requested, reason)
            assert(requested.target <= maximum, "Weapon level must be between 1 and " .. maximum .. ".")
            weaponLevel = requested.target
        end
        text = "1"
    end
    -- GetItemNumInfo's MaxNum reads UPBZInventoryInfo.HasMaxAmount, not a stack cap.
    -- The reflected mutation parameter is int32; game-specific constraints still apply.
    assert(mode == nil or mode == "add" or (mode == "set" and item.itemType == 0 and not item.equipment),
        "Setting an exact quantity is only available for supported inventory items.")
    local calculate = mode == "set" and Policy.set or Policy.add
    local plan, reason = calculate(current, text)
    assert(plan, reason)
    plan.id, plan.input, plan.weaponLevel = item.id, input, weaponLevel
    plan.duplicate = duplicate
    plan.pickup = Policy.attributePickup(item.id, plan.delta)
    plan.composition = fragmentComposition(context, item, plan)
    plan.kind = item.kind
    plan.mode = mode
    plan.acquiredAmount = acquiredAmount
    plan.world = context.world:GetAddress()
    return plan
end

function Inventory.apply(context, item, plan)
    Inventory.assertCurrent(context)
    assert(item.id == plan.id and item.kind == plan.kind and context.world:GetAddress() == plan.world, "Selection or world changed. Reopen the editor.")
    local fresh = Inventory.prepare(context, item, plan.input, plan.mode)
    assert(fresh.before == plan.before and fresh.target == plan.target and fresh.maximum == plan.maximum
        and fresh.acquiredAmount == plan.acquiredAmount and fresh.weaponLevel == plan.weaponLevel,
        "The inventory changed. Enter the amount again.")
    if fresh.story then
        assert(plan.story and fresh.tag == plan.tag and fresh.parent == plan.parent and fresh.parentBefore == plan.parentBefore,
            "The story item changed. Select it again.")
        -- bPushWidget=true lets the game queue the pickup entry and AddTagWhenHas for its own popup.
        context.backpack:AddPropsToBackPack(1, FName(item.id), true)
        local actual = Inventory.count(context, item)
        local composed = actual ~= 1 and fresh.itemType == 5 and fresh.parentBefore ~= nil
            and Inventory.count(context, { id = fresh.parent }) > fresh.parentBefore
        print(string.format("[PBZInventoryEditor] Story grant submitted once id=%s type=%d actual=%d composed=%s tag=%s nativeTag=%s\n",
            item.id, fresh.itemType, actual, tostring(composed), fresh.tag or "None", tostring(fresh.nativeTag)))
        assert(actual == 1 or composed, "The game did not report the story item. Stop; do not repeat the grant.")
        return actual
    end
    if plan.composition then
        local a, b = plan.composition, fresh.composition
        assert(b and a.output == b.output and a.outputBefore == b.outputBefore and a.outputTarget == b.outputTarget
            and a.acquired == b.acquired and a.required == b.required and a.outputPerSet == b.outputPerSet,
            "Fragment recipe or completed material quantity changed. Select the item again.")
    end
    if plan.duplicate and item.equipment == "accessory" then
        return applyAccessoryDuplicate(context, item, plan)
    end
    if plan.duplicate then
        local before, reason, info = Inventory.weaponDuplicate(context, item)
        assert(before and before.before == plan.duplicate.before and before.maximumBefore == plan.duplicate.maximumBefore,
            reason or "Weapon changed. Select it again.")
        -- Native duplicate grants assign the current cycle. Change only this owned weapon's counter instead.
        local spec = EQUIPMENT[item.equipment]
        local level = context.backpack:GetWeaponLevel(FName(item.gameId), spec.normal)
        assert(type(level) == "number" and level >= 1 and level % 1 == 0, "Current weapon level is unavailable.")
        info.ReincarnationCount = before.target
        local checked, actual = pcall(function()
            assert(context.backpack:GetWeaponLevel(FName(item.gameId), spec.normal) == level, "Weapon level changed unexpectedly.")
            return Inventory.weaponMaxLevel(context, item)
        end)
        if not checked or actual ~= before.maximumTarget then
            info.ReincarnationCount = before.before
            error("The game did not confirm a five-level increase. Duplicate counter restored.")
        end
        if item.equipment == "shaqi" then info.bDirty = true end
        print(string.format("[PBZInventoryEditor] Duplicate confirmed id=%s copies=%d->%d maximum=%d->%d level=%d\n",
            item.gameId, before.before, before.target, before.maximumBefore, actual, level))
        return actual
    end
    if item.equipment then
        local spec = EQUIPMENT[item.equipment]
        local id = FName(item.gameId)
        if item.soulPreview then
            context.backpack:SnapSoulWeapon(id, spec.normal)
        elseif item.equipment == "accessory" then
            context.backpack:PushAccessoryToInventory(id, false)
        elseif item.equipment == "medicine" then
            context.backpack:PushMedicineToInventory(id, false, false)
        elseif item.equipment == "outfit" then
            -- Marks in-memory account data shared by every slot; the game writes it to disk on its next save.
            appearance(context):UnlockOutfit(id)
        else
            context.backpack:AddWeaponItem(id, spec.normal, false, false, false)
        end
        return nil
    end
    if item.kind == "dust" then
        context.backpack:AddDustNum(fresh.delta)
        return nil -- Dust may be processed by the game's update queue. Read back without resending.
    end
    if fresh.delta == 0 then return fresh.before end
    if fresh.delta < 0 then
        context.backpack:RemovePropsFromBackPack(-fresh.delta, FName(item.id), true)
    else
        context.backpack:AddPropsToBackPack(fresh.delta, FName(item.id), fresh.pickup)
    end
    local actual = Inventory.count(context, item)
    if fresh.composition then
        local composition = fresh.composition
        local outputActual = Inventory.count(context, { id = composition.output })
        print(string.format("[PBZInventoryEditor] Fragment composition id=%s before=%d added=%d remainder=%d expectedRemainder=%d output=%s outputBefore=%d outputActual=%d outputExpected=%d\n",
            item.id, fresh.before, fresh.delta, actual, composition.remainder, composition.output,
            composition.outputBefore, outputActual, composition.outputTarget))
        assert(actual == composition.remainder and outputActual == composition.outputTarget,
            "Fragment composition did not match the game's recipe. Stop; do not repeat the grant.")
    else
        assert(actual == fresh.target,
        "The game did not report the requested quantity. Stop and inspect the log; do not repeat blindly.")
    end
    return actual
end

return Inventory
