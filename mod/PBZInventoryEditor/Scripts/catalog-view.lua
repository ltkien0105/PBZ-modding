local View = {}
function View.isStory(item)
    return item.equipment == nil and item.kind == nil and type(item.itemType) == "number"
        and item.itemType >= 1 and item.itemType <= 5
end
function View.isEditable(item)
    return item.equipment ~= nil or item.kind == "dust" or item.itemType == 0 or View.isStory(item)
end
function View.editorLanguage(language)
    language = tostring(language or ""):lower()
    if language:match("^vi") then return "vi" end
    if language:match("^zh") then return "zh" end
    return "en"
end
-- Localization lookup failures can return the key itself, not just an empty string.
function View.nameCandidate(value, id, key)
    if type(value) ~= "string" then return nil end
    value = value:match("^%s*(.-)%s*$")
    if value == "" or value == "None" or value == id or (key ~= "" and value == key)
        or value:match("^I_%d+$") or value:match("^F_%d+$") or value:match("^FS_%d+$") then return nil end
    return value
end
function View.filter(rows, query, showReadOnly, tab, category)
    local result = {}
    for _, item in ipairs(rows) do
        local itemTab = item.equipment or "items"
        if (not tab or itemTab == tab)
            and (tab ~= "items" or category == nil or item.category == category)
            and item.showInCatalog ~= false and (showReadOnly ~= false or View.isEditable(item))
            and (query == "" or item.searchName:find(query, 1, true)
            or item.searchId:find(query, 1, true)) then result[#result + 1] = item end
    end
    return result
end
function View.page(count, requested, size)
    local pages = math.max(1, math.ceil(count / size))
    local page = math.max(1, math.min(requested, pages))
    return page, pages, (page - 1) * size + 1, math.min(page * size, count)
end

function View.iconFrame(minX, minY, maxX, maxY, size)
    if maxX < minX or maxY < minY then return nil end
    local width, height = maxX - minX + 1, maxY - minY + 1
    local target = 0.48 * size
    local longestEdge = math.max(width, height)
    if longestEdge >= target then return nil end
    local scale = math.min(8, target / longestEdge)
    return { scale = scale, x = (0.5 - (minX + maxX + 1) / (2 * size)) * scale,
        y = (0.5 - (minY + maxY + 1) / (2 * size)) * scale }
end
return View
