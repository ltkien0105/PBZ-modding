local Inventory = {}
local Policy = require("quantity-policy")
local UEHelpers = require("UEHelpers")
local View = require("catalog-view")
local TABLE_PATH = "/Game/PBZContent/DataTable/Item/DT_InventoryData.DT_InventoryData"
local DUST_ID = "PBZInventoryEditor.RemnantDust" -- Editor identity, never passed as a game item ID.
local DUST_ICON = "/Game/PBZContent/UI/Texture/PauseMenu/T_Dust_V2.T_Dust_V2"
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
}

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

local function subsystem(className, world)
    local found
    for _, object in ipairs(FindAllOf(className) or {}) do
        if sameWorld(object, world) then
            if found then error("Multiple matching " .. className .. " instances; refusing to guess.") end
            found = object
        end
    end
    assert(found, className .. " is unavailable. Load a save first.")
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

function Inventory.assertCurrent(context)
    local current = Inventory.context()
    assert(current.world:GetAddress() == context.world:GetAddress()
        and current.backpack:GetAddress() == context.backpack:GetAddress()
        and Inventory.valid(context.pawn) and current.pawn:GetAddress() == context.pawn:GetAddress(),
        "World or inventory changed. Close and reopen the menu.")
    return current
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
        local library = StaticFindObject("/Script/Engine.Default__KismetTextLibrary")
        local found = library:FindTextInLocalizationTable(row.ItemName.Namespace:ToString(), key, out, "")
        return found and out.OutText and out.OutText:ToString() or ""
    end)
    local name = localized and View.nameCandidate(result, id, key)
    if name then return name end
    local cached, value = pcall(function() return row.ItemName.ValueCache:ToString() end)
    return cached and View.nameCandidate(value, id, key) or nil
end

function Inventory.language(context)
    Inventory.assertCurrent(context)
    local library = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
    assert(Inventory.valid(library), "The engine localization library is unavailable.")
    local language = library:GetCurrentLanguage():ToString()
    assert(language ~= "", "The active text language is unavailable.")
    return language
end
function Inventory.fold(value)
    local library = StaticFindObject("/Script/Engine.Default__KismetTextLibrary")
    assert(Inventory.valid(library), "The engine text library is unavailable.")
    return library:TextToLower(FText(value)):ToString()
end
local function equipmentTable(spec)
    local path = "/Game/PBZContent/DataTable/UI/" .. spec.table .. "." .. spec.table
    local data = StaticFindObject(path)
    if not Inventory.valid(data) and type(LoadAsset) == "function" then data = LoadAsset(path) end
    assert(Inventory.valid(data), "Equipment table is not loaded: " .. spec.table)
    local rowStruct = data:GetRowStruct()
    assert(Inventory.valid(rowStruct) and rowStruct:GetFullName():match("[^.]+$") == spec.struct,
        "Unsupported equipment table layout: " .. spec.table)
    return data
end

function Inventory.setIcon(context, image, item, detail)
    Inventory.assertCurrent(context)
    image:SetBrushResourceObject(nil)
    if item.kind == "dust" then
        local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local path = system:MakeSoftObjectPath(DUST_ICON)
        image:SetBrushFromSoftTexture(system:Conv_SoftObjPathToSoftObjRef(path), true)
        return
    end
    if item.equipment then
        local spec = EQUIPMENT[item.equipment]
        local row = equipmentTable(spec):FindRow(item.rowName)
        assert(row, "Equipment row is unavailable.")
        local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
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
    local data = StaticFindObject(TABLE_PATH)
    assert(Inventory.valid(data), "Inventory table is unavailable.")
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

-- Names petals after their flower ("Petal · Flower · 2/4") and logs read-only collection progress.
local function labelFlowerPetals(context, rows, items)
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
                    local count = Inventory.count(context, { id = id })
                    if count > 0 then owned = owned + 1 else missing[#missing + 1] = id end
                end
                print(string.format("[PBZInventoryEditor] Flower progress id=%s name=%s flower=%d petals=%d/%d missing=%s\n",
                    flower.id, flower.name, Inventory.count(context, flower), owned, #ordered,
                    #missing > 0 and table.concat(missing, ",") or "none"))
            end)
            if not ok then print("[PBZInventoryEditor] Flower petals unavailable for " .. flower.id .. ": " .. tostring(reason) .. "\n") end
        end
    end
    print(string.format("[PBZInventoryEditor] Flower petal labels=%d\n", labeled))
end

function Inventory.catalog(context)
    Inventory.assertCurrent(context)
    local data = StaticFindObject(TABLE_PATH)
    assert(Inventory.valid(data), "DT_InventoryData is not loaded. Open the game's inventory, then retry.")
    local rowStruct = data:GetRowStruct()
    assert(Inventory.valid(rowStruct) and rowStruct:GetFullName():find("PBZItemDataStruct", 1, true),
        "Inventory table layout is not supported.")
    local rows, seen, hidden, unnamed = {}, {}, 0, 0
    local pagesByBook = {}
    local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    assert(Inventory.valid(system), "The engine asset library is unavailable.")
    local language = Inventory.language(context):lower()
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
            showInCatalog = name ~= nil or hasIcon,
            itemType = itemType,
        }
        seen[id] = item
        if itemType == 2 then
            local book = row.IntegrationItemID:ToString()
            if book ~= "" and book ~= "None" then
                pagesByBook[book] = pagesByBook[book] or {}
                pagesByBook[book][id] = item
            end
        end
        if not name then
            unnamed = unnamed + 1
        end
        if not item.showInCatalog then hidden = hidden + 1 end
        item.searchName, item.searchId = Inventory.fold(item.name), Inventory.fold(item.id)
        rows[#rows + 1] = item
    end)
    assert(#rows > 0, "The inventory catalog is empty.")
    labelBookPages(context, seen, pagesByBook, language)
    labelFlowerPetals(context, rows, seen)
    assert(not seen[DUST_ID], "Reserved currency identity conflicts with the game catalog.")
    local config = StaticFindObject("/Game/PBZContent/DataTable/DA_Inventorydata.DA_Inventorydata")
    local dustName = Inventory.valid(config) and displayName(context.pipeline, { ItemName = config.DustText }, DUST_ID)
    dustName = dustName or (language:match("^vi") and "Bụi Tàn Dư" or "Remnant Dust")
    rows[#rows + 1] = {
        id = DUST_ID, kind = "dust", name = dustName, hasIcon = true, showInCatalog = true,
        searchName = Inventory.fold(dustName .. " Remnant Dust Bụi Tàn Dư"),
        searchId = Inventory.fold(DUST_ID),
    }
    local starters = {}
    for group, spec in pairs(EQUIPMENT) do
        local entries = {}
        local ids = {}
        local scanned, differentId, missingName, missingIcon, fallbacks = 0, 0, 0, 0, 0
        local ok, reason = pcall(function()
            equipmentTable(spec):ForEachRow(function(rowName, row)
                scanned = scanned + 1
                local rowKey = tostring(rowName)
                local gameId = row.ItemId:ToString()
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
                    print(string.format("[PBZInventoryEditor] Accessory excluded (cut content) row=%s id=%s\n", rowKey, gameId))
                    return
                end
                local iconPath = system:Conv_SoftObjectReferenceToString(row[spec.icon or "Icon"]):ToString()
                local hasIcon = iconPath ~= "" and iconPath ~= "None"
                if not hasIcon then missingIcon = missingIcon + 1 end
                if not hasIcon then
                    if group == "weapon" then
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
            print(string.format("[PBZInventoryEditor] Soul Temper preview base=%s textId=%s name=%s\n",
                base.gameId, textId, name))
        end
    end
    for _, item in ipairs(rows) do
        if item.equipment == "weapon" then
            print(string.format("[PBZInventoryEditor] Main weapon visible row=%s itemId=%s name=%s\n",
                tostring(item.rowName), item.gameId, item.name))
        end
    end
    print(string.format("[PBZInventoryEditor] Catalog total=%d hidden-no-name-or-icon=%d unresolved=%d\n", #rows, hidden, unnamed))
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
        else
            owned = context.backpack:HasWeapon(id, EQUIPMENT[item.equipment].normal)
        end
        assert(type(owned) == "boolean", "Unexpected equipment ownership result.")
        return owned and 1 or 0
    end
    if item.kind == "dust" then
        assert(context.controller.Pawn:GetAddress() == context.pawn:GetAddress(), "Player changed. Reopen the editor.")
        local library = StaticFindObject("/Script/ProjectPBZ.Default__PBZBlueprintFunctionLibrary")
        assert(Inventory.valid(library), "The game's Dust library is unavailable.")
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

function Inventory.accessoryMaxRefine(context, item)
    Inventory.assertCurrent(context)
    local maximum = context.backpack:GetAccessoryMaxRefineLevel(FName(item.gameId))
    assert(type(maximum) == "number" and maximum % 1 == 0 and maximum >= 0, "Accessory refine limit is unavailable.")
    return maximum
end

function Inventory.accessoryDuplicate(context, item)
    Inventory.assertCurrent(context)
    if item.equipment ~= "accessory" or Inventory.count(context, item) ~= 1 then return nil end
    local found
    context.backpack.Accessories:ForEach(function(key, value)
        if key:get():ToString() == item.gameId then found = value:get() end
    end)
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

-- Reads the row each time so the plan reflects current ownership and tags; returns plan or nil, reason code.
function Inventory.storyPlan(context, item)
    Inventory.assertCurrent(context)
    assert(View.isStory(item), "Not a story item.")
    local data = StaticFindObject(TABLE_PATH)
    assert(Inventory.valid(data), "Inventory table is unavailable.")
    local row = data:FindRow(item.rowName)
    assert(row and row.ItemId:ToString() == item.id and tonumber(row.ItemType) == item.itemType,
        "Story item row could not be verified.")
    local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    assert(Inventory.valid(system), "The engine asset library is unavailable.")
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
    print(string.format("[PBZInventoryEditor] Story state id=%s type=%d current=%d parent=%s parentOwned=%s tag=%s tagPresent=%s dialogueGroups=%d petals=%d flow=%s showSubsequent=%s result=%s\n",
        item.id, item.itemType, state.current, parent == "" and "None" or parent, tostring(parentOwned), tag or "None",
        tostring(state.tagPresent), groups, petals, state.hasFlow and flow or "None", tostring(state.showSubsequent), plan and "claimable" or reason))
    if plan then
        plan.parent = parent
        if item.itemType == 5 and parent ~= "" then plan.parentBefore = Inventory.count(context, { id = parent }) end
    end
    return plan, reason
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
        local key = row[spec.name].Key:ToString()
        local resolved = context.backpack[spec.lookup](context.backpack, FName(item.gameId))
        local resolvedKey = resolved[spec.name].Key:ToString()
        local resolvedId = resolved.ItemId:ToString()
        if key == "" or key == "None" or resolvedKey ~= key or resolvedId ~= item.gameId then
            print(string.format("[PBZInventoryEditor] Equipment lookup mismatch group=%s row=%s itemId=%s expectedKey=%s actualKey=%s actualItemId=%s\n",
                item.equipment, tostring(item.rowName), item.gameId, key, resolvedKey, resolvedId))
            error("The game did not resolve the selected equipment ID.")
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
