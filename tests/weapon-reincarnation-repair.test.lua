local policy = dofile("mod/PBZInventoryEditor/Scripts/quantity-policy.lua")

-- Minimum duplicate counter that keeps a weapon's level within min(60, 30 + 5 * copies).
local cases = { [1] = 0, [30] = 0, [31] = 1, [35] = 1, [36] = 2, [40] = 2, [45] = 3, [50] = 4, [55] = 5, [60] = 6, [99] = 6 }
for level, copies in pairs(cases) do
    assert(policy.requiredReincarnation(level) == copies, "level " .. level)
end
-- The repaired counter always yields a limit at or above the stored level.
for level = 1, 60 do
    local copies = policy.requiredReincarnation(level)
    assert(math.min(60, 30 + 5 * copies) >= level, "limit below level " .. level)
    if copies > 0 then assert(math.min(60, 30 + 5 * (copies - 1)) < level, "counter not minimal at " .. level) end
end
for _, invalid in ipairs({ -1, 1.5, "60", false }) do
    assert(policy.requiredReincarnation(invalid) == nil)
end
assert(policy.requiredReincarnation(nil) == nil)
print("Weapon reincarnation repair: minimal counters for levels 1-60 and invalid input passed")
