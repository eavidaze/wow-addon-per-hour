local Module = {
    Name = "Gold", TagName = "gold", ShortName = "g",
    RateDivisor = 10000, RateDecimals = 2,
    UpdateWhilePaused = false,
    RegisteredEvents = {
        "CHAT_MSG_MONEY", "CHAT_MSG_LOOT", "QUEST_TURNED_IN", "QUEST_LOOT_RECEIVED", "PLAYER_MONEY",
        "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_ITEM_UPDATE", "QUEST_FINISHED", "QUEST_DETAIL", "QUEST_GREETING",
        "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
        "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED",
        "PLAYER_ALIVE", "PLAYER_UNGHOST",
        "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED",
        "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
        "TAXIMAP_OPENED", "MERCHANT_UPDATE", "UI_ERROR_MESSAGE",
    },
}
PerHour.Modules.Gold = Module

local CONTEXT_EVENTS = {
    MAIL_SHOW = "mail", MAIL_CLOSED = "mail", TRADE_SHOW = "trade", TRADE_CLOSED = "trade",
    MERCHANT_SHOW = "merchant", MERCHANT_CLOSED = "merchant", BANKFRAME_OPENED = "bank", BANKFRAME_CLOSED = "bank",
}
local SOURCES = { loot_money = true, loot_item = true, item_reward = true, quest_money = true,
    consumable = true, repair = true, transport = true, quest_turnin = true }

local function Readable(value, kind)
    return not (issecretvalue and issecretvalue(value)) and type(value) == kind
end

local function Integer(value)
    return Utils:IsFiniteNumber(value) and value >= 0 and value == math.floor(value)
end

local function Running()
    local state = Module.State
    return state and state.HasStarted and not state.HasPaused and not state.PendingRestore
        and PerHour.Session.InWorld
end

local function ExternalItems()
    if Module.State and next(Module.State.ExternalContexts) then return true end
    for _, name in ipairs({ "MailFrame", "TradeFrame", "MerchantFrame", "BankFrame" }) do
        local frame = _G[name]
        if frame and frame:IsShown() then return true end
    end
    return false
end

-- Escape localized format strings, including positional placeholders and literal percent signs.
local function FormatPattern(format)
    if not Readable(format, "string") then return end
    local captures = {}
    local pattern = format:gsub("%%(%d+)%$([sd])", function(index, kind)
        captures[#captures + 1] = tonumber(index)
        return kind == "s" and "\001" or "\002"
    end)
    if #captures == 0 then
        pattern = format:gsub("%%([sd])", function(kind)
            captures[#captures + 1] = #captures + 1
            return kind == "s" and "\001" or "\002"
        end)
    end
    pattern = pattern:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        :gsub("\001", "(.-)"):gsub("\002", "(%%d+)")
    return "^" .. pattern .. "$", captures
end

local function MatchFormat(text, format)
    local pattern, order = FormatPattern(format)
    if not pattern then return end
    local values = { text:match(pattern) }
    if #values == 0 then return end
    local result = {}
    for index, value in ipairs(values) do result[order[index]] = value end
    return unpack(result)
end

local function MoneyFromText(text)
    local total, found = 0, false
    for _, coin in ipairs({ { GOLD_AMOUNT, 10000 }, { SILVER_AMOUNT, 100 }, { COPPER_AMOUNT, 1 } }) do
        local pattern = FormatPattern(coin[1])
        local value = pattern and text:match(pattern:sub(2, -2))
        if value then
            total, found = total + tonumber(value) * coin[2], true
        end
    end
    if found and Integer(total) then return total end
end

local function Refresh()
    BaseModule:UpdateRates(Module)
    if PerHour.SessionPanels then PerHour.SessionPanels:Invalidate() end
end

local function ResolveEntry(entry)
    if entry.pricingVersion and entry.direction < 0 then
        if not Module.State.ValuationLedger:ResolveExpense(entry) then return false end
    else
        -- Pending M1 entries keep their original vendor policy without rewriting
        -- old history. Only new records opt into optional market providers.
        local pricing = PerHour.Pricing
        local quote = entry.pricingVersion and pricing:GetQuote(entry.itemID, entry.itemLink, entry.vendorPricesOnly)
            or (not entry.pricingVersion and pricing:GetVendorQuote(entry.itemID, entry.itemLink))
        if not quote then return false end
        entry.unitPrice, entry.pending = quote.unitPrice, nil
        if entry.pricingVersion then pricing:ApplyQuote(entry, quote) end
        entry.amount = entry.quantity * quote.unitPrice * entry.direction
    end
    if not PerHour.GoldGroups:IsIgnored(Module.State.Ignored,entry) then
        Module.State.Element = Module.State.Element + entry.amount
    end
    return true
end

local function Record(source, amount, itemLink, quantity, direction, questID)
    local state = Module.State
    local current = PerHour.Session.Current
    current.eventSequence = (current.eventSequence or 0) + 1
    local entry = {
        id = current.id .. ":" .. current.eventSequence,
        elapsed = state.Time + math.max(0, GetTime() - state.UpdatedAt),
        timestamp = GetServerTime(),
        source = source, amount = amount, direction = direction or (amount < 0 and -1 or 1),
        questID = questID,
    }
    if itemLink then
        entry.itemLink, entry.quantity = itemLink, quantity
        entry.itemID = tonumber(itemLink:match("item:(%d+)"))
        entry.amount, entry.pending = 0, true
        entry.pricingVersion = 1
        entry.vendorPricesOnly = PerHour.Stores.Settings:GetVendorPricesOnly()
        if entry.direction < 0 then
            state.ValuationLedger:AddExpense(entry)
            state.InventoryLosses[entry.itemID] = math.max(0, (state.InventoryLosses[entry.itemID] or 0) - quantity)
            state.ItemDebits[entry.itemID] = (state.ItemDebits[entry.itemID] or 0) + quantity
        end
    end
    local resolved = itemLink and ResolveEntry(entry)
    if resolved and entry.amount == 0 then state.ValuationLedger:Discard(entry); return end
    table.insert(state.History, entry)
    if itemLink then
        if entry.direction > 0 then state.ValuationLedger:AddIncome(entry) end
        if not resolved then
            local pending = state.PendingPrices[entry.itemID] or {}
            state.PendingPrices[entry.itemID] = pending
            table.insert(pending, entry)
            C_Item.RequestLoadItemDataByID(entry.itemID)
        end
    else
        state.Element = state.Element + amount
    end
    Refresh()
    return entry
end

local function DiscardValuelessItem(entry)
    Module.State.ValuationLedger:Discard(entry)
    for index, recorded in ipairs(Module.State.History) do
        if recorded == entry then table.remove(Module.State.History, index); break end
    end
    for index = #Module.State.QuestItems, 1, -1 do
        if Module.State.QuestItems[index].entry == entry then table.remove(Module.State.QuestItems, index) end
    end
end

local function SettlePendingPrices(itemID)
    local pending = Module.State.PendingPrices[itemID]
    if not pending then return false end
    local index, changed = 1, false
    while index <= #pending do
        local entry = pending[index]
        if ResolveEntry(entry) then
            table.remove(pending, index)
            if entry.amount == 0 then DiscardValuelessItem(entry) end
            changed = true
        else index = index + 1 end
    end
    if #pending == 0 then Module.State.PendingPrices[itemID] = nil end
    return changed
end

local function RetryPendingPrices()
    local state = Module.State
    if not state.HasStarted or state.PendingRestore or not PerHour.Session.InWorld then return end
    -- Read the cache first: a load reply may have arrived during verification or
    -- a loading screen. Snapshot IDs because requests can reply synchronously.
    local itemIDs, changed = {}, false
    for itemID in pairs(state.PendingPrices) do itemIDs[#itemIDs + 1] = itemID end
    for _, itemID in ipairs(itemIDs) do
        if SettlePendingPrices(itemID) then changed = true end
        if state.PendingPrices[itemID] then C_Item.RequestLoadItemDataByID(itemID) end
    end
    if changed then Refresh() end
end

-- Quest loot supplies identity, while the localized loot message remains the
-- single accounting event. Match the complete item link and quantity in either
-- event order; never attribute an arbitrary reward to the last quest turned in.
local function AssociateQuestItem(receipt)
    local now, pending = GetTime(), Module.State.QuestItems
    local match, matches, ambiguous = nil, 0, false
    for index = #pending, 1, -1 do
        local candidate = pending[index]
        if now - candidate.at > 2 then
            table.remove(pending, index)
        elseif candidate.link == receipt.link and candidate.quantity == receipt.quantity then
            if candidate.ambiguous then ambiguous = true end
            if (candidate.entry ~= nil) ~= (receipt.entry ~= nil) then
                match, matches = candidate, matches + 1
            end
        end
    end
    if ambiguous then return end
    if matches == 1 then
        local entry = receipt.entry or match.entry
        entry.questID = receipt.questID or match.questID
        if PerHour.SessionPanels then PerHour.SessionPanels:Invalidate() end
        for index, candidate in ipairs(pending) do
            if candidate == match then table.remove(pending, index); break end
        end
        return
    end
    if matches > 1 then
        -- Do not choose between indistinguishable concurrent receipts.
        for _, candidate in ipairs(pending) do
            if candidate.link == receipt.link and candidate.quantity == receipt.quantity then candidate.ambiguous = true end
        end
        receipt.ambiguous = true
    end
    receipt.at = now
    table.insert(pending, receipt)
end

-- Inventory is evidence of consumption, never evidence of income. Transfers and sales
-- must not become farming gains or consumable expenses just because bag counts change.
local function LoadInventoryMetadata(item)
    if item.metadataReady then return end
    local _, _, _, _, _, _, _, _, _, _, _, classID = C_Item.GetItemInfo(item.link)
    if not Utils:IsReadableNumber(classID) then return end
    if classID == 0 or classID == 7 then
        local _, spellID = C_Item.GetItemSpell(item.link)
        if Utils:IsReadableNumber(spellID) then item.spellID = spellID end
    end
    item.metadataReady = true
end

local function Inventory()
    local items = {}
    local ammoID = GetInventoryItemID and GetInventoryItemID("player", 0)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and Integer(info.itemID) and Integer(info.stackCount) and Readable(info.hyperlink, "string") then
                local item = items[info.itemID]
                if item then item.count = item.count + info.stackCount
                else items[info.itemID] = { count = info.stackCount, link = info.hyperlink } end
            end
        end
    end
    -- Retain resolved metadata while the same item link remains in the bags.
    for itemID, item in pairs(items) do
        item.equippedAmmo = Integer(ammoID) and itemID == ammoID or nil
        local previous = Module.State.Inventory[itemID]
        if previous and previous.link == item.link and previous.metadataReady then
            item.metadataReady, item.spellID = true, previous.spellID
        else LoadInventoryMetadata(item) end
    end
    return items
end

-- Required-item APIs belong to the open quest dialog and may be empty by the
-- time QUEST_TURNED_IN arrives. Keep identity and quantities before completion.
local ReconcileQuestDeliveries, ReconcileInventory
local function CaptureQuestDelivery(preserve)
    local state = Module.State
    local questID, count = GetQuestID(), GetNumQuestItems()
    if not Integer(questID) or questID < 1 or not Integer(count) then return end
    local previous = preserve and state.QuestDelivery
    if previous and previous.questID ~= questID then previous = nil end
    if previous and previous.expires and GetTime() > previous.expires then
        state.QuestDelivery = nil
        return
    end
    if count == 0 and previous then return end
    local inventory, items = Inventory(), {}
    -- Settle earlier deliveries before taking another baseline: bags may
    -- already have changed even though BAG_UPDATE_DELAYED has not arrived.
    ReconcileInventory(inventory)
    for index = 1, count do
        local _, _, quantity = GetQuestItemInfo("required", index)
        local link = GetQuestItemLink("required", index)
        local itemID = Readable(link, "string") and tonumber(link:match("item:(%d+)"))
        if itemID and itemID > 0 and Integer(quantity) and quantity > 0 then
            local old = previous and previous.items[itemID]
            local item = items[itemID]
            if item then item.quantity = item.quantity + quantity
            else
                items[itemID] = { itemID = itemID, link = link, quantity = quantity,
                    before = old and old.before or (inventory[itemID] and inventory[itemID].count or 0),
                    debits = old and old.debits or (state.ItemDebits[itemID] or 0) }
            end
        end
    end
    -- Item links may load after the first dialog event. Preserve already known
    -- requirements until QUEST_ITEM_UPDATE can supply the remaining metadata.
    if previous then
        for itemID, item in pairs(previous.items) do if not items[itemID] then items[itemID] = item end end
    end
    state.QuestDelivery = { questID = questID, items = items, expires = previous and previous.expires }
end

ReconcileQuestDeliveries = function(current)
    local state, index = Module.State, 1
    while index <= #state.QuestDeliveries do
        local delivery = state.QuestDeliveries[index]
        if GetTime() <= delivery.expires then
            for itemID, item in pairs(delivery.items) do
                local debits = state.ItemDebits[itemID] or 0
                local remaining = current[itemID] and current[itemID].count or 0
                if item.before - remaining - (debits - item.debits) >= item.quantity
                    and (state.InventoryLosses[itemID] or 0) >= item.quantity then
                    -- Allocate each observed loss once, including overlapping
                    -- turn-ins of the same item before the bag event arrives.
                    delivery.items[itemID] = nil
                    local entry = Record("quest_turnin", 0, item.link, item.quantity, -1, delivery.questID)
                    if entry then entry.elapsed, entry.timestamp = delivery.elapsed, delivery.timestamp end
                end
            end
        end
        if not next(delivery.items) or GetTime() > delivery.expires then table.remove(state.QuestDeliveries, index)
        else index = index + 1 end
    end
end

local function ResetRuntime(preserveDeliveries)
    local state = Module.State
    state.LastMoney = GetMoney()
    if not preserveDeliveries then state.Inventory, state.InventoryLosses = Inventory(), {} end
    state.Casts, state.LastCasts, state.Expense, state.QuestItems = {}, {}, nil, {}
    state.QuestDelivery = nil
    if not preserveDeliveries then state.QuestDeliveries, state.ItemDebits = {}, {} end
    state.SelfResurrect = nil
    state.ExternalContexts, state.IgnorePushedUntil = {}, 0
    state.RepairCost = GetRepairAllCost()
    state.TaxiCosts = {}
    if NumTaxiNodes then
        for index = 1, NumTaxiNodes() do state.TaxiCosts[index] = TaxiNodeCost(index) end
    end
end

local function CaptureCast(spellID, guid)
    local state, items = Module.State, {}
    for itemID, item in pairs(PerHour.Consumption:Candidates(spellID, state.Inventory)) do
        items[itemID] = { count = item.count, link = item.link, debits = state.ItemDebits[itemID] or 0 }
    end
    if not next(items) then return end
    local cast = { at = GetTime(), items = items, spellID = spellID, guid = guid }
    table.insert(state.Casts, cast)
    return cast
end

local function ReconcileCasts(current)
    local state, index = Module.State, 1
    for guid, at in pairs(state.LastCasts) do
        if GetTime() - at > 60 then state.LastCasts[guid] = nil end
    end
    while index <= #state.Casts do
        local cast, remove = state.Casts[index], false
        if GetTime() - cast.at > ((cast.succeeded or cast.selfResurrect) and 2 or 60) or ExternalItems() then
            remove = true
        elseif cast.succeeded then
            local consumed, ambiguous
            for itemID, before in pairs(cast.items) do
                local count = current[itemID] and current[itemID].count or 0
                local debits = (state.ItemDebits[itemID] or 0) - before.debits
                if before.count - count - debits > 0 and (state.InventoryLosses[itemID] or 0) > 0 then
                    if consumed then ambiguous = true end
                    consumed = before
                end
            end
            if consumed then
                remove = true
                if not ambiguous then Record("consumable", 0, consumed.link, 1, -1) end
            end
        end
        if remove then
            if state.SelfResurrect == cast then state.SelfResurrect = nil end
            table.remove(state.Casts, index)
        else index = index + 1 end
    end
end

local function ExpectedInventoryLoss(itemID)
    local state, now = Module.State, GetTime()
    local candidate = state.QuestDelivery
    if candidate and candidate.items[itemID] and (not candidate.expires or now <= candidate.expires) then return true end
    for _, delivery in ipairs(state.QuestDeliveries) do
        if delivery.items[itemID] and now <= delivery.expires then return true end
    end
    if Running() and not ExternalItems() then
        for _, cast in pairs(state.Casts) do
            if cast.items[itemID] and now - cast.at <= ((cast.succeeded or cast.selfResurrect) and 2 or 60) then return true end
        end
    end
    return false
end

ReconcileInventory = function(current)
    local state = Module.State
    state.InventoryRefreshToken = nil
    for itemID, before in pairs(state.Inventory) do
        local loss = before.count - (current[itemID] and current[itemID].count or 0)
        if loss > 0 then state.InventoryLosses[itemID] = (state.InventoryLosses[itemID] or 0) + loss end
    end
    state.Inventory = current
    -- Recognize accepted expenses before retiring other losses. Keep evidence
    -- briefly when the bag event precedes cast success or quest completion.
    ReconcileQuestDeliveries(current)
    if Running() then ReconcileCasts(current) end
    for itemID, quantity in pairs(state.InventoryLosses) do
        if quantity == 0 or not ExpectedInventoryLoss(itemID) then
            if quantity > 0 then state.ValuationLedger:Retire(itemID, quantity) end
            state.InventoryLosses[itemID] = nil
        end
    end
end

local function QueueInventoryRefresh()
    local state = Module.State
    if state.InventoryRefreshToken then return end
    local token = {}
    state.InventoryRefreshToken = token
    C_Timer.After(0, function()
        if Module.State ~= state or state.InventoryRefreshToken ~= token then return end
        state.InventoryRefreshToken = nil
        if not state.HasStarted or state.PendingRestore or not PerHour.Session.InWorld then return end
        ReconcileInventory(Inventory())
    end)
end

Module.CustomReset = function()
    Module.State.History, Module.State.PendingPrices = {}, {}
    Module.State.Ignored = {}
    Module.State.ValuationLedger = PerHour.Pricing:CreateLedger(Module.State.History)
    Module.State.Inventory, Module.State.Casts, Module.State.LastCasts, Module.State.Expense = {}, {}, {}, nil
    Module.State.InventoryLosses = {}
    Module.State.ExternalContexts, Module.State.IgnorePushedUntil = {}, 0
    Module.State.QuestItems = {}
    Module.State.QuestDelivery, Module.State.QuestDeliveries, Module.State.ItemDebits = nil, {}, {}
    Module.State.SelfResurrect = nil
    if PerHour.SessionPanels then PerHour.SessionPanels:Invalidate() end
end

function Module:SetIncluded(itemID,direction,included)
    local state=self.State
    if state.Disabled or state.PendingRestore or type(included) ~= "boolean" or not Integer(itemID) or itemID < 1
        or (direction ~= 1 and direction ~= -1) then return false end
    local found=false
    for _,entry in ipairs(state.History) do
        if entry.itemID == itemID and entry.direction == direction then found=true; break end
    end
    if not found then return false end
    state.Ignored[PerHour.GoldGroups:Key({itemID=itemID,direction=direction})]=not included or nil
    state.Element=0
    for _,entry in ipairs(state.History) do
        if not entry.pending and not PerHour.GoldGroups:IsIgnored(state.Ignored,entry) then
            state.Element=state.Element+entry.amount
        end
    end
    return true
end

Module.CustomShowDetails = function() PerHour.SessionPanels:ShowCurrent() end

Module.CustomStart = ResetRuntime
local function ResumeRuntime()
    ResetRuntime(true)
    if Module.State.HasStarted and not Module.State.PendingRestore and PerHour.Session.InWorld then
        ReconcileInventory(Inventory())
    end
    RetryPendingPrices()
end
Module.CustomTrackingChanged = ResumeRuntime
Module.CustomWorldEntered = ResumeRuntime
Module.CustomRestoreFinished = ResumeRuntime
Module.CustomOnUpdate = function(self)
    local state = Module.State
    if not state.HasStarted or state.PendingRestore or not PerHour.Session.InWorld then return true end
    -- Explicit lifecycle samples (pause/resume and save) also capture losses
    -- whose bag notification has not arrived; ordinary timer ticks stay cheap.
    if not self or next(state.InventoryLosses) or next(state.QuestDeliveries) or (Running() and next(state.Casts)) then
        ReconcileInventory(Inventory())
    end
    return true
end

Module.CustomSaveSession = function()
    local context = { version = 2, history = Module.State.History, ignored = Module.State.Ignored }
    if next(Module.State.InventoryLosses) then
        context.inventoryLosses = {}
        for itemID, quantity in pairs(Module.State.InventoryLosses) do context.inventoryLosses[itemID] = quantity end
    end
    return context
end

Module.CustomRestoreSession = function(context)
    if type(context) ~= "table" or context.version ~= 2 or type(context.history) ~= "table"
        or not PerHour.GoldGroups:ValidIgnored(context.ignored) then return false end
    if context.inventoryLosses ~= nil then
        if type(context.inventoryLosses) ~= "table" then return false end
        for itemID, quantity in pairs(context.inventoryLosses) do
            if not Integer(itemID) or itemID < 1 or not Integer(quantity) or quantity < 1 then return false end
        end
    end
    local total, count = 0, 0
    for index, entry in pairs(context.history) do
        if not Integer(index) or index < 1 or type(entry) ~= "table"
            or not Utils:IsFiniteNumber(entry.elapsed) or entry.elapsed < 0
            or not Readable(entry.source, "string") or not SOURCES[entry.source]
            or not Utils:IsFiniteNumber(entry.amount) or entry.amount ~= math.floor(entry.amount)
            or (entry.direction ~= 1 and entry.direction ~= -1) then return false end
        if entry.amount * entry.direction < 0 then return false end
        if entry.timestamp ~= nil and (not Integer(entry.timestamp) or entry.timestamp > 4294967295) then return false end
        if entry.questID ~= nil and (not Integer(entry.questID) or entry.questID < 1) then return false end
        if entry.source == "quest_turnin" and (not entry.itemID or not entry.questID or entry.direction ~= -1) then return false end
        if entry.itemID then
            if not Integer(entry.itemID) or entry.itemID < 1 or not Integer(entry.quantity) or entry.quantity < 1
                or not Readable(entry.itemLink, "string") then return false end
            if entry.retiredQuantity ~= nil and (entry.direction ~= 1 or not Integer(entry.retiredQuantity)
                or entry.retiredQuantity < 1 or entry.retiredQuantity > entry.quantity) then return false end
            if entry.pricingVersion ~= nil then
                if not PerHour.Pricing:ValidateEntry(entry) then return false end
            elseif entry.valuations ~= nil or entry.priceSource ~= nil or entry.priceMetric ~= nil then return false
            elseif entry.pending then
                if entry.pending ~= true or entry.amount ~= 0 then return false end
            elseif not Integer(entry.unitPrice)
                or entry.amount ~= entry.quantity * entry.unitPrice * entry.direction then return false end
        elseif entry.pending or entry.pricingVersion ~= nil or entry.valuations ~= nil or entry.retiredQuantity ~= nil
            or entry.priceSource ~= nil or entry.priceMetric ~= nil then return false end
        if not PerHour.GoldGroups:IsIgnored(context.ignored,entry) then total=total+entry.amount end
        count=count+1
    end
    if count ~= #context.history or total ~= Module.State.Element then return false end
    for index = 1, count do if context.history[index] == nil then return false end end
    local ledger = PerHour.Pricing:CreateLedger(context.history)
    if not ledger then return false end
    -- Runtime cast/quest correlations do not survive reload. Their observed
    -- losses still leave stock, without inventing an unconfirmed expense.
    for itemID, quantity in pairs(context.inventoryLosses or {}) do ledger:Retire(itemID, quantity) end
    Module.State.History, Module.State.PendingPrices = context.history, {}
    Module.State.Ignored=context.ignored
    Module.State.ValuationLedger = ledger
    ResetRuntime()
    for _, entry in ipairs(context.history) do
        if entry.pending then
            local pending = Module.State.PendingPrices[entry.itemID] or {}
            Module.State.PendingPrices[entry.itemID] = pending
            table.insert(pending, entry)
        end
    end
    -- Cache settlement and new requests start only after session verification.
    if PerHour.SessionPanels then PerHour.SessionPanels:Invalidate() end
    return true
end

Module.FormatValue = function(value)
    local rounded = math.floor(math.abs(value) + 0.5)
    return (value < 0 and "-" or "") .. string.format("%dg %ds %dc",
        math.floor(rounded / 10000), math.floor(rounded / 100) % 100, rounded % 100)
end

Module.CustomFormatAnnouncement = function(total, duration, perHour)
    return string.format("%s/h - %s (%s estimated net total)", perHour, duration, total)
end

Module.CustomGetContext = function()
    return PerHour.Pricing:GetPolicyNote(PerHour.Stores.Settings:GetVendorPricesOnly()) .. " Recorded prices stay fixed."
        .. (next(Module.State.PendingPrices) and " Item prices pending." or "")
end

Module.CustomOnEvent = function(self, event, ...)
    local state = Module.State
    local first, second, third, fourth = ...
    if event == "UI_ERROR_MESSAGE" then
        state.Expense = nil
        return
    end
    local context = CONTEXT_EVENTS[event]
    if context then
        local closed = event:match("CLOSED$")
        state.ExternalContexts[context] = not closed or nil
        if closed then state.IgnorePushedUntil = GetTime() + 1 end
        state.Casts = {}
        state.SelfResurrect = nil
        state.QuestItems = {}
        state.QuestDelivery = nil
        state.RepairCost = GetRepairAllCost()
        ReconcileInventory(Inventory())
        return
    end
    if event == "TAXIMAP_OPENED" or event == "MERCHANT_UPDATE" then
        -- Native calls may close their window before the secure post-hook runs.
        -- Keep the quote while it is still available, then require an actual debit.
        state.RepairCost = GetRepairAllCost()
        if event == "TAXIMAP_OPENED" and NumTaxiNodes then
            for index = 1, NumTaxiNodes() do state.TaxiCosts[index] = TaxiNodeCost(index) end
        end
        return
    end
    -- A delayed item lookup belongs to the original accepted event, even while paused.
    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if not Integer(first) or not Readable(second, "boolean") or not second then return end
        local pending = state.PendingPrices[first]
        if pending then
            if SettlePendingPrices(first) then Refresh() end
        end
        -- Metadata replies are not bag changes. Resolve only this item's missing
        -- metadata; repeated replies for known items require no native queries.
        local item = state.Inventory[first]
        if item then LoadInventoryMetadata(item)
        else
            -- A new arrival may precede BAG_UPDATE_DELAYED. Coalesce those
            -- discoveries instead of walking every bag for every data reply.
            local count = C_Item.GetItemCount(first)
            if Integer(count) and count > 0 then QueueInventoryRefresh() end
        end
        return
    end
    if event == "PLAYER_MONEY" then
        local current, previous = GetMoney(), state.LastMoney
        state.LastMoney = current
        if Running() and Integer(current) and Integer(previous) and current < previous then
            local expense = state.Expense
            state.Expense = nil
            if expense and GetTime() - expense.at <= 2 and previous - current <= expense.maximum
                and (not expense.exact or previous - current == expense.maximum) then
                Record(expense.source, current - previous)
            end
        end
        return
    end
    if event == "BAG_UPDATE_DELAYED" then
        -- These actions were accepted before pausing. Their original deadline
        -- and timestamp survive; new paused actions never enter this queue.
        ReconcileInventory(Inventory())
        return
    end
    if not Running() then return end
    if event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        local cast = state.SelfResurrect
        if cast and GetTime() - cast.at <= 2 and UnitIsDeadOrGhost and not UnitIsDeadOrGhost("player") then
            cast.succeeded, cast.at = true, GetTime()
            ReconcileInventory(Inventory())
        end
    elseif event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" or event == "QUEST_ITEM_UPDATE" then
        if event ~= "QUEST_ITEM_UPDATE" or state.QuestDelivery then
            CaptureQuestDelivery(event ~= "QUEST_PROGRESS")
        end
    elseif event == "QUEST_FINISHED" then
        -- Native close/completion events can precede QUEST_TURNED_IN. Allow
        -- that ordering briefly without keeping canceled dialogs indefinitely.
        if state.QuestDelivery then state.QuestDelivery.expires = GetTime() + 2 end
    elseif event == "QUEST_DETAIL" or event == "QUEST_GREETING" then
        state.QuestDelivery = nil
    elseif event == "CHAT_MSG_MONEY" then
        if not Readable(first, "string") then return end
        local money = MatchFormat(first, YOU_LOOT_MONEY_GUILD) or MatchFormat(first, LOOT_MONEY_SPLIT_GUILD)
            or MatchFormat(first, YOU_LOOT_MONEY) or MatchFormat(first, LOOT_MONEY_SPLIT)
        local amount = money and MoneyFromText(money)
        if amount and amount > 0 then Record("loot_money", amount) end
    elseif event == "CHAT_MSG_LOOT" then
        if not Readable(first, "string") or ExternalItems() then return end
        local link, quantity, source
        for index, format in ipairs({ LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF_MULTIPLE,
            LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF }) do
            link, quantity = MatchFormat(first, format)
            if link then
                if (index == 2 or index == 4) and GetTime() < state.IgnorePushedUntil then return end
                source = (index == 2 or index == 4) and "item_reward" or "loot_item"
                break
            end
        end
        quantity = tonumber(quantity) or 1
        if link and link:match("item:%d+") and Integer(quantity) and quantity > 0 then
            local entry = Record(source, 0, link, quantity, 1)
            if entry and source == "item_reward" then AssociateQuestItem({ link = link, quantity = quantity, entry = entry }) end
        end
    elseif event == "QUEST_LOOT_RECEIVED" then
        if not Integer(first) or first < 1 or not Readable(second, "string") or not second:match("item:%d+")
            or not Integer(third) or third < 1 or ExternalItems() or GetTime() < state.IgnorePushedUntil then return end
        AssociateQuestItem({ questID = first, link = second, quantity = third })
    elseif event == "QUEST_TURNED_IN" then
        local delivery = state.QuestDelivery
        if Integer(first) and delivery and delivery.questID == first then
            state.QuestDelivery = nil
            if not delivery.expires or GetTime() <= delivery.expires then
                delivery.expires = GetTime() + 2
                delivery.elapsed = state.Time + math.max(0, GetTime() - state.UpdatedAt)
                delivery.timestamp = GetServerTime()
                table.insert(state.QuestDeliveries, delivery)
                ReconcileInventory(Inventory())
            end
        end
        if Integer(first) and Integer(third) and third > 0 then Record("quest_money", third, nil, nil, nil, first) end
    elseif event:match("^UNIT_SPELLCAST_") then
        local spellID = event == "UNIT_SPELLCAST_SENT" and fourth or third
        if not Readable(first, "string") or first ~= "player" or not Integer(spellID) then return end
        local guid = event == "UNIT_SPELLCAST_SENT" and third or second
        if not Readable(guid, "string") or guid == "" then guid = nil end
        local cast, castIndex
        for index, pending in ipairs(state.Casts) do
            if (guid and pending.guid == guid) or (not guid and pending.spellID == spellID and not pending.succeeded) then
                cast, castIndex = pending, index
                break
            end
        end
        if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
            if cast and not cast.succeeded then table.remove(state.Casts, castIndex) end
            return
        end
        if ExternalItems() then return end
        -- A player action can arrive before the deferred discovery callback.
        -- Capture its inventory baseline before matching a consumable's spell.
        if state.InventoryRefreshToken then ReconcileInventory(Inventory()) end
        if guid and state.LastCasts[guid] then return end
        if not cast then cast = CaptureCast(spellID, guid) end
        if not cast then return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if guid then state.LastCasts[guid] = GetTime() end
            cast.succeeded, cast.at = true, GetTime()
            ReconcileInventory(Inventory())
        end
    end
end

-- Reincarnation is a self-resurrection action, not a normal player cast. Only
-- observe its native button/API; require revival and an actual Ankh loss.
if C_DeathInfo and C_DeathInfo.UseSelfResurrectOption then
    hooksecurefunc(C_DeathInfo, "UseSelfResurrectOption", function(optionType, spellID)
        if PerHour.Modules.Gold ~= Module or not Running() or ExternalItems() then return end
        if not Integer(optionType) or not Integer(spellID) or optionType ~= Enum.SelfResurrectOptionType.Spell
            or (spellID ~= 20608 and spellID ~= 21169) then return end
        local state = Module.State
        if state.SelfResurrect then return end
        state.SelfResurrect = CaptureCast(spellID)
        if state.SelfResurrect then state.SelfResurrect.selfResurrect = true end
    end)
end

local function ExpenseIntent(source, maximum, exact)
    if PerHour.Modules.Gold ~= Module or not Running() or not Integer(maximum) or maximum <= 0 then return end
    Module.State.Expense = { source = source, maximum = maximum, exact = exact, at = GetTime() }
end

-- Observe native actions without replacing secure functions or initiating transactions.
if RepairAllItems then
    hooksecurefunc(_G, "RepairAllItems", function(useGuildBank)
        if not useGuildBank then
            local price = GetRepairAllCost()
            ExpenseIntent("repair", Integer(price) and price > 0 and price or (Module.State and Module.State.RepairCost), true)
        end
    end)
end
if TakeTaxiNode then
    hooksecurefunc(_G, "TakeTaxiNode", function(index)
        local price = TaxiNodeCost(index)
        ExpenseIntent("transport", Integer(price) and price > 0 and price or (Module.State and Module.State.TaxiCosts[index]), true)
    end)
end

local function SingleRepairIntent()
    if InRepairMode and InRepairMode() then
        local price = GetRepairAllCost()
        ExpenseIntent("repair", Integer(price) and price > 0 and price or (Module.State and Module.State.RepairCost))
    end
end
for _, method in ipairs({ "PickupContainerItem", "UseContainerItem" }) do
    if C_Container[method] then hooksecurefunc(C_Container, method, SingleRepairIntent) end
end
if PickupInventoryItem then hooksecurefunc(_G, "PickupInventoryItem", SingleRepairIntent) end
