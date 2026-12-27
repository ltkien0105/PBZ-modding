local Policy = {}
local MAX_INT = 2147483647
local function integer(value)
    return type(value) == "number" and value == value and value % 1 == 0 and value >= 0 and value <= MAX_INT
end
function Policy.add(current, input)
    if not integer(current) then return nil, "Current quantity is outside the supported integer range." end
    local value = type(input) == "string" and input:match("^%s*(%d+)%s*$")
    if not value then return nil, "Enter a positive whole number." end
    value = tonumber(value)
    if not integer(value) or value == 0 then return nil, "Enter a positive whole number within the supported integer range." end
    -- Check before addition; this numeric bound is not a gameplay stack limit.
    if value > MAX_INT - current then return nil, "The resulting quantity exceeds the signed int32 range." end
    return { before = current, maximum = MAX_INT, target = current + value, delta = value }
end
function Policy.set(current, input)
    if not integer(current) then return nil, "Current quantity is outside the supported integer range." end
    local digits = type(input) == "string" and input:match("^%s*(%d+)%s*$")
    local target = digits and tonumber(digits)
    if not integer(target) then return nil, "Enter a whole number from 0 to 2147483647." end
    return { before = current, maximum = MAX_INT, target = target, delta = target - current }
end
function Policy.weaponDuplicate(copies, maximum, dataLimit)
    dataLimit = dataLimit or 60
    if not integer(copies) or not integer(maximum) or maximum < 1 or not integer(dataLimit) or dataLimit < 1
        or maximum ~= math.min(dataLimit, 30 + 5 * math.min(copies, 6)) then
        return nil, "Weapon duplicate state is unavailable."
    end
    if copies >= 6 or maximum + 5 > math.min(60, dataLimit) then
        return nil, "The weapon has reached the game's duplicate level limit."
    end
    return { before = copies, target = copies + 1, maximumBefore = maximum, maximumTarget = maximum + 5 }
end

-- Max level is min(60, 30 + 5 * min(copies, 6)), so a weapon at level L needs at least
-- ceil((L - 30) / 5) duplicate counters. NG+ re-acquisition rewrites the counter from the
-- cycle (e.g. +2 in NG+2), which can leave a level-60 weapon displaying +2.
function Policy.requiredReincarnation(level)
    if not integer(level) then return nil end
    return math.max(0, math.min(6, math.ceil((level - 30) / 5)))
end

-- Accessories: native GetAccessoryMaxRefineLevel (0x14698B900, build 26367565) returns
-- MaxRefineLevel + min(ReincarnationCount, 6, #HighCycleAccessoryLevelDatas).
function Policy.accessoryMaxRefine(baseMax, copies, highCycle)
    return baseMax + math.min(copies, 6, highCycle)
end
function Policy.accessoryDuplicate(copies, maximum, current, baseMax, highCycle)
    if not integer(copies) or not integer(maximum) or not integer(current) or not integer(baseMax)
        or not integer(highCycle) or current > maximum
        or maximum ~= Policy.accessoryMaxRefine(baseMax, copies, highCycle) then
        return nil, "Accessory duplicate state is unavailable."
    end
    local target = Policy.accessoryMaxRefine(baseMax, copies + 1, highCycle)
    if target <= maximum then
        return nil, "The accessory has reached the game's duplicate refine limit."
    end
    return { before = copies, target = copies + 1, maximumBefore = maximum, maximumTarget = target, current = current }
end

function Policy.attributePickup(id, delta)
    -- Fragments pass the same flag through native auto-crafting to the completed material.
    return delta > 0 and (id == "Item_001" or id == "Item_002"
        or id == "Item_Piece_001" or id == "Item_Piece_002")
end

-- Story items (ItemType 1 Book, 2 BookPage, 3 Letter, 4 MemoryFlower, 5 MemoryFlowerPetal).
-- IDs whose world pickup runs quest logic the item path cannot reproduce. Empty: R_02001 was
-- verified to start its quest from the tag once the player is in its pickup area.
Policy.WORLD_FLOW_ITEMS = {}

-- Returns a plan, or nil plus a reason code the UI localizes.
function Policy.storyClaim(state)
    local itemType = state.itemType
    if not integer(itemType) or itemType < 1 or itemType > 5 then return nil, "unsupported" end
    if not integer(state.current) then return nil, "unsupported" end
    if state.current ~= 0 then return nil, "owned" end
    if Policy.WORLD_FLOW_ITEMS[state.id] then return nil, "world" end
    -- Memory flower DialogueGroupIDs are the memory playback read by the flower UI, not a world trigger.
    if state.hasFlow or (itemType <= 3 and (state.dialogueGroups or 0) > 0) then return nil, "flow" end
    if itemType == 2 and not state.parentOwned then return nil, "book" end
    -- A flower with petals is composed by the game from its petals; granting it directly skips them.
    if itemType == 4 and (state.petals or 0) > 0 then return nil, "petals" end
    return {
        id = state.id, itemType = itemType, before = 0, target = 1, delta = 1,
        tag = state.tag, tagBefore = state.tagPresent == true,
        -- Native AddPropsToBackPack queues AddTagWhenHas for the pickup popup only in these cases.
        nativeTag = state.tag ~= nil and (itemType == 2 or itemType == 5 or state.showSubsequent == true),
    }
end

-- Story items normally exist once. Returns a plan that keeps one copy, or nil when there is nothing extra.
function Policy.singleCopy(itemType, current)
    if not integer(itemType) or itemType < 1 or itemType > 5 then return nil end
    if not integer(current) or current <= 1 then return nil end
    return { before = current, target = 1, delta = 1 - current }
end

-- "done": nothing left; "wait": the pickup popup is open (the game applies a queued tag on close);
-- "apply": the popup closed and the tag is still missing, so add it once.
function Policy.storyTagAction(plan, tagPresent, pickupClosed)
    if not plan.tag or tagPresent then return "done" end
    if not pickupClosed then return "wait" end
    return "apply"
end

function Policy.fragmentOutput(id)
    if id == "Item_Piece_001" then return "Item_001" end
    if id == "Item_Piece_002" then return "Item_002" end
end

function Policy.compose(total, required, outputBefore, outputPerSet)
    if not integer(total) or not integer(required) or required == 0
        or not integer(outputBefore) or not integer(outputPerSet) or outputPerSet == 0 then
        return nil, "Invalid fragment recipe or quantity."
    end
    local sets = math.floor(total / required)
    if sets > math.floor((MAX_INT - outputBefore) / outputPerSet) then
        return nil, "Composed quantity exceeds the signed int32 range."
    end
    return { remainder = total % required, outputBefore = outputBefore,
        outputTarget = outputBefore + sets * outputPerSet, required = required, outputPerSet = outputPerSet }
end
return Policy
