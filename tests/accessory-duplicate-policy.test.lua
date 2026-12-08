local policy = dofile("mod/PBZInventoryEditor/Scripts/quantity-policy.lua")
-- Native formula: MaxRefineLevel + min(ReincarnationCount, 6, #HighCycleAccessoryLevelDatas).
for copies = 0, 5 do
    local plan = assert(policy.accessoryDuplicate(copies, 3 + copies, 0, 3, 6))
    assert(plan.target == copies + 1 and plan.maximumTarget == 4 + copies)
end
assert(not policy.accessoryDuplicate(6, 9, 0, 3, 6))        -- native counter cap 6
assert(not policy.accessoryDuplicate(7, 9, 0, 3, 8))        -- cycle counter already above 6
assert(not policy.accessoryDuplicate(2, 5, 0, 3, 2))        -- data has only two high-cycle tiers
assert(policy.accessoryDuplicate(1, 4, 4, 3, 2).maximumTarget == 5)
assert(not policy.accessoryDuplicate(0, 3, 0, 3, 0))        -- no high-cycle data at all
assert(not policy.accessoryDuplicate(0, 4, 0, 3, 6))        -- reported limit disagrees with formula
assert(not policy.accessoryDuplicate(0, 3, 4, 3, 6))        -- refine above limit
assert(not policy.accessoryDuplicate(-1, 3, 0, 3, 6))
assert(not policy.accessoryDuplicate(0.5, 3, 0, 3, 6))
assert(not policy.accessoryDuplicate(0, nil, 0, 3, 6))
print("Accessory duplicate policy: native formula, +6 cap, data cap, invalid state passed.")
