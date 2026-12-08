local policy = dofile("mod/PBZInventoryEditor/Scripts/quantity-policy.lua")
for copies = 0, 5 do
    local before = 30 + copies * 5
    local plan = assert(policy.weaponDuplicate(copies, before))
    assert(plan.before == copies and plan.target == copies + 1)
    assert(plan.maximumBefore == before and plan.maximumTarget == before + 5)
end
assert(not policy.weaponDuplicate(6, 60))
assert(not policy.weaponDuplicate(0, 60))
assert(not policy.weaponDuplicate(-1, 30))
assert(not policy.weaponDuplicate(0.5, 30))
assert(not policy.weaponDuplicate(0, nil))
assert(not policy.weaponDuplicate(0, 33))
assert(not policy.weaponDuplicate(2, 40, 40))
assert(not policy.weaponDuplicate(0, 30, 34))
assert(policy.weaponDuplicate(0, 30, 40).maximumTarget == 35)
assert(policy.attributePickup("Item_001", 1))
assert(policy.attributePickup("Item_002", 20))
assert(not policy.attributePickup("Item_001", 0))
assert(not policy.attributePickup("Item_002", -1))
for _, id in ipairs({ "Item_Piece_001", "Item_Piece_002" }) do
    assert(policy.attributePickup(id, 1)) -- Completing an existing partial set.
    assert(policy.attributePickup(id, 4)) -- One complete set.
    assert(policy.attributePickup(id, 8)) -- Multiple sets in one grant.
    assert(not policy.attributePickup(id, 0))
    assert(not policy.attributePickup(id, -4))
end
assert(not policy.attributePickup("Item_Piece_003", 4))
assert(not policy.attributePickup("Book_08", 1))
print("Weapon duplicate policy: six increments, native cap, invalid state and attribute pickup routing passed.")
