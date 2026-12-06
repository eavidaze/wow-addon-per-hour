-- Native APIs exercised by the Gold tracker; no price lookup or bag gain is mocked
-- at the module boundary, so tests cover the client events and their ordering.
local fixture = { money = 1000000, items = {}, bags = {}, requests = {}, repairCost = 0, taxiCost = 0 }
YOU_LOOT_MONEY = "You loot %s"
LOOT_MONEY_SPLIT = "Your share of the loot is %s."
YOU_LOOT_MONEY_GUILD = "You loot %s (%s deposited to guild bank)"
LOOT_MONEY_SPLIT_GUILD = "Your share of the loot is %s (%s deposited to guild bank)."
GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %s.", "You receive item: %sx%d."

function fixture.link(id) return "|cffffffff|Hitem:" .. id .. ":0:0:0|h[Item " .. id .. "]|h|r" end
function GetMoney() return fixture.money end
function GetInventoryItemID(unit, slot)
    assert(unit == "player" and slot == 0, "consumption only reads equipped ammunition")
    return fixture.ammo
end
function UnitIsDeadOrGhost(unit) return fixture.dead or false end
function GetServerTime() return 1795262400 + math.floor(GetTime()) end
function GetQuestID() return fixture.questID or 0 end
function GetNumQuestItems() return #(fixture.requiredItems or {}) end
function GetQuestItemInfo(kind, index)
    assert(kind == "required", "only quest requirements are used for delivery expenses")
    local item = fixture.requiredItems[index]
    return "Item " .. item.id, 100000 + item.id, item.quantity
end
function GetQuestItemLink(kind, index)
    assert(kind == "required", "only quest requirements are used for delivery expenses")
    local item = fixture.requiredItems[index]
    if not item.unavailable then return fixture.link(item.id) end
end
date = os.date
function GetRepairAllCost() return fixture.repairCost end
function InRepairMode() return fixture.repairMode or false end
function RepairAllItems() end
function PickupInventoryItem() end
function TakeTaxiNode() end
function TaxiNodeCost() return fixture.taxiCost end
function NumTaxiNodes() return 1 end
function GetMoneyString(copper)
    return string.format("%dg %ds %dc", math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end
Enum = Enum or {}
Enum.CurrencyType = {Copper=1,Silver=2,Gold=3}
Enum.SelfResurrectOptionType = {Spell=0,Item=1}
C_DeathInfo = {UseSelfResurrectOption=function() end}
C_PetInfo = {CanPetEatItem=function(id) return fixture.items[id] and fixture.items[id].petFood or false end}
C_Spell = {
    GetSpellName=function(id) return fixture.spells and fixture.spells[id] end,
    IsRangedAutoAttackSpell=function(id) return id == 75 or id == 3018 end,
}
MoneyFormatterPresets = {CompactWithZero={}}
MoneyFormatterUtil = {FormatDenomination=function(config,denomination,amount)
    assert(config == MoneyFormatterPresets.CompactWithZero,"single coins use the native compact preset")
    return tostring(amount)..({"c","s","g"})[denomination]
end}
function GameTooltip:SetHyperlink(link) self:ClearLines(); self.hyperlink = link end
C_Item = {
    GetItemQualityColor = function(quality)
        local colors = {
            [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 },
            [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
        }
        local r,g,b=unpack(colors[quality])
        return r,g,b,string.format("ff%02x%02x%02x",math.floor(r*255+0.5),math.floor(g*255+0.5),math.floor(b*255+0.5))
    end,
    GetItemIconByID = function(id) return 100000 + id end,
    GetItemInfo = function(value)
        local id = type(value) == "number" and value or tonumber(value:match("item:(%d+)"))
        local item = fixture.items[id]
        if not item or item.available == false then return end
        return "Item " .. id, fixture.link(id), item.quality or 1, 1, 1, "Type", "Subtype", 20, "", 100000 + id,
            item.price, item.class or 0, 1, item.bindType or 0
    end,
    GetItemSpell = function(value)
        local id = tonumber(value:match("item:(%d+)"))
        local item = fixture.items[id]
        if item and item.spell then return "Use", item.spell end
    end,
    GetItemCount = function(id)
        local count = 0
        for _, item in pairs(fixture.bags) do
            if item.id == id then count = count + item.count end
        end
        return count
    end,
    RequestLoadItemDataByID = function(id) fixture.requests[id] = true end,
}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 20 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local item = bag == 0 and fixture.bags[slot]
        if item then return { itemID = item.id, stackCount = item.count, hyperlink = fixture.link(item.id) } end
    end,
}
function fixture.reset()
    TSM_API, Auctionator = nil, nil
    fixture.money, fixture.items, fixture.bags, fixture.requests = 1000000, {}, {}, {}
    fixture.repairCost, fixture.taxiCost, fixture.repairMode = 0, 0, false
    fixture.questID, fixture.requiredItems = nil, {}
    fixture.ammo, fixture.dead, fixture.spells = nil, false, {}
    MailFrame, TradeFrame, MerchantFrame, BankFrame = nil, nil, nil, nil
end
return fixture
