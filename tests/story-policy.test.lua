local policy = dofile("mod/PBZInventoryEditor/Scripts/quantity-policy.lua")
policy.WORLD_FLOW_ITEMS.R_02001 = true -- Exercise the world-flow lock regardless of the shipped list.

local function state(overrides)
    local value = { id = "R_TEST", itemType = 2, current = 0, parentOwned = true, dialogueGroups = 0 }
    for key, entry in pairs(overrides or {}) do value[key] = entry end
    return value
end
local function reason(overrides)
    local plan, code = policy.storyClaim(state(overrides))
    assert(plan == nil, "expected a blocked claim")
    return code
end

-- Claimable page: a single copy, with the row tag carried into the plan.
local plan = assert(policy.storyClaim(state({ tag = "quest.test.1", tagPresent = false })))
assert(plan.before == 0 and plan.target == 1 and plan.delta == 1 and plan.itemType == 2)
assert(plan.tag == "quest.test.1" and plan.tagBefore == false and plan.nativeTag == true)

-- Native pickup queues the tag for pages and petals, or when the row shows UI on later pickups.
assert(policy.storyClaim(state({ itemType = 5, tag = "t" })).nativeTag == true)
assert(policy.storyClaim(state({ itemType = 3, tag = "t" })).nativeTag == false)
assert(policy.storyClaim(state({ itemType = 3, tag = "t", showSubsequent = true })).nativeTag == true)
assert(policy.storyClaim(state({ itemType = 4 })).nativeTag == false)
for itemType = 1, 5 do
    if itemType ~= 2 then assert(policy.storyClaim(state({ itemType = itemType, parentOwned = false }))) end
end

-- Blocked cases return reason codes for the UI.
assert(reason({ itemType = 0 }) == "unsupported")
assert(reason({ itemType = 6 }) == "unsupported")
assert(reason({ itemType = 2.5 }) == "unsupported")
assert(reason({ current = -1 }) == "unsupported")
assert(reason({ current = 1 }) == "owned")
assert(reason({ current = 3, itemType = 5 }) == "owned")
assert(reason({ id = "R_02001" }) == "world")
assert(reason({ hasFlow = true }) == "flow")
assert(reason({ dialogueGroups = 2 }) == "flow")
assert(reason({ itemType = 3, dialogueGroups = 1 }) == "flow")
assert(policy.storyClaim(state({ itemType = 5, dialogueGroups = 1 })))
assert(policy.storyClaim(state({ itemType = 4, dialogueGroups = 1 })))
assert(reason({ itemType = 5, hasFlow = true }) == "flow")
assert(reason({ parentOwned = false }) == "book")
assert(reason({ itemType = 4, petals = 6 }) == "petals")
assert(policy.storyClaim(state({ itemType = 4, petals = 0 })))
assert(policy.storyClaim(state({ itemType = 5, petals = 6 })))
-- Ownership is checked before the world-flow block, so an owned quest page reports "owned".
assert(reason({ id = "R_02001", current = 1 }) == "owned")

-- Tag handover: never touch the tag while the pickup screen is open; add it once only if still missing.
local tagged = { tag = "quest.test.1" }
assert(policy.storyTagAction({}, false, true) == "done")
assert(policy.storyTagAction(tagged, true, false) == "done")
assert(policy.storyTagAction(tagged, true, true) == "done")
assert(policy.storyTagAction(tagged, false, false) == "wait")
assert(policy.storyTagAction(tagged, false, true) == "apply")
print("Story item claim and tag policy: passed")

-- Extra copies: keep exactly one, never touch a normal count, a missing item or an ordinary material.
for itemType = 1, 5 do
    local plan = assert(policy.singleCopy(itemType, 43))
    assert(plan.before == 43 and plan.target == 1 and plan.delta == -42)
end
assert(policy.singleCopy(1, 2).delta == -1)
assert(policy.singleCopy(4, 1) == nil and policy.singleCopy(4, 0) == nil)
assert(policy.singleCopy(4, -3) == nil and policy.singleCopy(4, 1.5) == nil and policy.singleCopy(4, nil) == nil)
assert(policy.singleCopy(0, 43) == nil and policy.singleCopy(6, 43) == nil and policy.singleCopy(nil, 43) == nil)
print("Story item single-copy policy: passed")
