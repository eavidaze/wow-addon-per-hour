-- Class abilities consume reagents rather than casting the reagent item's Use
-- spell. Keep these rules separate from crafting, which is not a farming expense.
local Consumption = {}
PerHour.Consumption = Consumption
local rules, names, nameRules, references = {}, {}, {}, {}
local function Define(spells, items)
    local rule = { items = items }
    for _, spellID in ipairs(spells) do
        rules[spellID] = rule
        references[#references + 1] = spellID
    end
end

Define({23028}, {17020}) -- Arcane Brilliance: Arcane Powder
Define({130,1706}, {17056}) -- Slow Fall / Levitate: Light Feather
Define({3561,3562,3563,3565,3566,3567}, {17031}) -- Teleports
Define({10059,11416,11417,11418,11419,11420}, {17032}) -- Portals
Define({21562,21564,27681,27683}, {17028,17029}) -- Prayers: Holy / Sacred Candle
Define({21849,21850}, {17021,17026}) -- Gift of the Wild: berries / thornroot
Define({20484,20739,20742,20747,20748}, {17034,17035,17036,17037,17038}) -- Rebirth seeds
Define({25782,25890,25894,25895,25898,25899,25916,25918}, {21177}) -- Greater Blessings
Define({19752}, {17033}) -- Divine Intervention: Symbol of Divinity
Define({1856,1857}, {5140}) -- Vanish: Flash Powder
Define({2094}, {5530}) -- Blind: Blinding Powder
Define({20608,21169}, {17030}) -- Reincarnation: Ankh
Define({131}, {17057}) -- Water Breathing: Shiny Fish Scales
Define({546}, {17058}) -- Water Walking: Fish Oil
Define({1122}, {5565}) -- Inferno: Infernal Stone
Define({18540}, {16583}) -- Ritual of Doom: Demonic Figurine
Define({697,698,691,712,1098,11725,11726,6353,17924,17877,18867,18868,18869,18870,18871,
    6201,6202,5699,11729,11730,693,20752,20755,20756,20757,
    6366,17951,17952,17953,2362,17727,17728}, {6265}) -- Soul Shards (known zero prices are omitted)
Define({6991}, "food") -- Feed Pet, including raw meat/fish without an item Use spell
Define({75,3018,2480,7918,7919,3044,14281,14282,14283,14284,14285,14286,14287,
    19434,20900,20901,20902,20903,20904,2643,14288,14289,14290,
    1978,13549,13550,13551,13552,13553,13554,13555,3034,14279,14280,
    3043,14275,14276,14277,5116,20736,14274,15629,15630,15631,15632,1510,14294,14295}, "ammo")

local function SpellName(spellID)
    if not names[spellID] and C_Spell and C_Spell.GetSpellName then
        local name = C_Spell.GetSpellName(spellID)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) then names[spellID] = name end
    end
    return names[spellID]
end

local function Rule(spellID)
    if rules[spellID] ~= nil then return rules[spellID] end
    -- Forever can add ranks/overrides. Match native localized names, never
    -- English tooltip text; keep the explicit IDs usable before names load.
    local name = SpellName(spellID)
    if name then
        if nameRules[name] then return nameRules[name] end
        local complete = true
        for _, reference in ipairs(references) do
            local referenceName = SpellName(reference)
            if referenceName then nameRules[referenceName] = rules[reference] else complete = false end
        end
        if nameRules[name] then rules[spellID] = nameRules[name]; return rules[spellID] end
        if complete then rules[spellID] = false end
    end
end

function Consumption:Candidates(spellID, inventory)
    local candidates, rule = {}, Rule(spellID)
    local kind = rule and rule.items
    if kind == "food" then
        for itemID, item in pairs(inventory) do
            if C_PetInfo and C_PetInfo.CanPetEatItem and C_PetInfo.CanPetEatItem(itemID) == true then
                candidates[itemID] = item
            end
        end
    elseif kind == "ammo" or (C_Spell and C_Spell.IsRangedAutoAttackSpell
        and C_Spell.IsRangedAutoAttackSpell(spellID) == true) then
        local itemID = GetInventoryItemID and GetInventoryItemID("player", 0)
        -- The final shot can empty the ammo slot before its success event.
        if itemID == nil then
            for id, item in pairs(inventory) do if item.equippedAmmo then candidates[id] = item end end
        end
        if type(itemID) == "number" and not (issecretvalue and issecretvalue(itemID)) and inventory[itemID] then
            candidates[itemID] = inventory[itemID]
        end
    elseif type(kind) == "table" then
        for _, itemID in ipairs(kind) do candidates[itemID] = inventory[itemID] end
    end
    for itemID, item in pairs(inventory) do
        if item.spellID == spellID then candidates[itemID] = item end
    end
    return candidates
end
