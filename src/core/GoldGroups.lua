-- Complete session aggregates. Recorded amounts are never repriced or erased.
local Groups={}
PerHour.GoldGroups=Groups

function Groups:Key(entry)
    if entry.itemID then
        return "item:"..entry.itemID..":"..entry.direction
    end
    return "source:"..entry.source..":"..entry.direction
end

function Groups:IsIgnored(ignored,entry)
    return ignored and ignored[self:Key(entry)] == true
end

function Groups:ValidIgnored(ignored)
    if type(ignored) ~= "table" then return false end
    for key,value in pairs(ignored) do
        local id,direction
        if type(key) == "string" then id,direction=key:match("^item:(%d+):(-?1)$") end
        if not id or tonumber(id) < 1 or value ~= true
            or key ~= self:Key({itemID=tonumber(id),direction=tonumber(direction)}) then return false end
    end
    return true
end

local function Quote(group,part)
    local key=table.concat({tostring(part.unitPrice),tostring(part.priceSource),tostring(part.priceMetric),tostring(part.acquired)},":")
    local quote=group.quotes[key]
    if not quote then
        quote={quantity=0,unitPrice=part.unitPrice,priceSource=part.priceSource,priceMetric=part.priceMetric,acquired=part.acquired}
        group.quotes[key]=quote; group.valuations[#group.valuations+1]=quote
    end
    quote.quantity=quote.quantity+(part.quantity or 0)
end

function Groups:Build(events,flow,ignored)
    local groups,byKey={},{}
    local outgoing=flow == "Expenses"
    for _,entry in ipairs(events or {}) do
        if not flow or (entry.direction < 0) == outgoing then
            local key=self:Key(entry)
            local group=byKey[key]
            if not group then
                group={id="gold:"..key,grouped=true,source=entry.source,direction=entry.direction,
                    itemID=entry.itemID,itemLink=entry.itemLink,quantity=0,eventCount=0,amount=0,
                    resolvedCount=0,pendingCount=0,excludedCount=0,sources={},questIDs={},valuations={},quotes={},
                    ignored=self:IsIgnored(ignored,entry) or false}
                byKey[key]=group; groups[#groups+1]=group
            end
            group.quantity=group.quantity+(entry.itemID and (entry.quantity or 1) or 1)
            group.eventCount=group.eventCount+1
            group.sources[entry.source]=true
            if group.source ~= entry.source and entry.itemID then
                group.source=outgoing and "item_expense" or "item_income"
            end
            if entry.timestamp and (not group.timestamp or entry.timestamp > group.timestamp) then
                group.timestamp,group.elapsed=entry.timestamp,entry.elapsed
            end
            if entry.questID then group.questIDs[entry.questID]=true end
            if entry.pending then group.pendingCount=group.pendingCount+1
            elseif entry.excluded then group.excludedCount=group.excludedCount+1
            else
                group.amount=group.amount+entry.amount
                group.resolvedCount=group.resolvedCount+1
            end
            if entry.itemID then
                if entry.valuations then
                    for _,part in ipairs(entry.valuations) do Quote(group,part) end
                else
                    Quote(group,{quantity=entry.quantity or 1,unitPrice=entry.unitPrice,
                        priceSource=entry.priceSource,priceMetric=entry.priceMetric,acquired=true})
                end
            end
        end
    end
    for _,group in ipairs(groups) do
        group.pending=group.pendingCount > 0
        group.excluded=group.excludedCount > 0
        group.questCount=0
        for id in pairs(group.questIDs) do group.questCount=group.questCount+1; group.questID=id end
        if group.questCount ~= 1 then group.questID=nil end
        local first,uniform,complete=nil,true,true
        for _,quote in ipairs(group.valuations) do
            if quote.unitPrice == nil then complete=false
            elseif not first then
                first=quote
                group.priceSource,group.priceMetric=quote.priceSource,quote.priceMetric
            else
                if quote.unitPrice ~= first.unitPrice then uniform=false end
                if quote.priceSource ~= group.priceSource or quote.priceMetric ~= group.priceMetric then
                    group.priceSource,group.priceMetric="mixed",nil
                end
            end
        end
        if first and uniform and complete then group.unitPrice=first.unitPrice end
        group.quotes=nil
    end
    table.sort(groups,function(a,b)
        local av,bv=math.abs(a.amount),math.abs(b.amount)
        if av ~= bv then return av > bv end
        if (a.timestamp or 0) ~= (b.timestamp or 0) then return (a.timestamp or 0) > (b.timestamp or 0) end
        return a.id < b.id
    end)
    return groups
end

function Groups:Select(groups,flow)
    local selected={}
    for _,group in ipairs(groups or {}) do
        if (group.direction < 0) == (flow == "Expenses") then selected[#selected+1]=group end
    end
    return selected
end

function Groups:Summary(groups)
    local summary,pending={coins=0,items=0,expenses=0},0
    for _,group in ipairs(groups or {}) do
        if not group.ignored then
            local key=group.direction < 0 and "expenses" or group.itemID and "items" or "coins"
            summary[key]=summary[key]+math.abs(group.amount)
            pending=pending+group.pendingCount
        end
    end
    return summary,summary.coins+summary.items-summary.expenses,pending
end

function Groups:Freeze(groups)
    for _,group in ipairs(groups or {}) do
        group.excludedCount=group.excludedCount+group.pendingCount
        group.pendingCount,group.pending=0,false
        group.excluded=group.excludedCount > 0
    end
end

function Groups:SetIncluded(groups,itemID,direction,included)
    if not Utils:IsFiniteNumber(itemID) or itemID < 1 or itemID ~= math.floor(itemID)
        or (direction ~= 1 and direction ~= -1) or type(included) ~= "boolean" then return false end
    for _,group in ipairs(groups or {}) do
        if group.itemID == itemID and group.direction == direction then
            group.ignored=not included
            return true
        end
    end
    return false
end

local function Integer(value)
    return Utils:IsFiniteNumber(value) and value >= 0 and value == math.floor(value)
end

function Groups:Validate(groups)
    if type(groups) ~= "table" then return false end
    local count,keys=0,{}
    for index,group in pairs(groups) do
        if not Integer(index) or index < 1 or index > #groups or type(group) ~= "table"
            or (group.direction ~= 1 and group.direction ~= -1) or type(group.source) ~= "string"
            or not Utils:IsFiniteNumber(group.amount) or group.amount ~= math.floor(group.amount)
            or group.amount*group.direction < 0 or not Integer(group.quantity) or group.quantity < 1
            or not Integer(group.eventCount) or group.eventCount < 1 or not Integer(group.resolvedCount)
            or not Integer(group.pendingCount) or not Integer(group.excludedCount)
            or group.eventCount ~= group.resolvedCount+group.pendingCount+group.excludedCount
            or type(group.ignored) ~= "boolean" or type(group.pending) ~= "boolean" or type(group.excluded) ~= "boolean"
            or group.pending ~= (group.pendingCount > 0) or group.excluded ~= (group.excludedCount > 0)
            or group.grouped ~= true or type(group.sources) ~= "table" or type(group.questIDs) ~= "table"
            or not Integer(group.questCount) or type(group.valuations) ~= "table" then return false end
        if group.itemID ~= nil and (not Integer(group.itemID) or group.itemID < 1 or type(group.itemLink) ~= "string") then return false end
        if group.ignored and not group.itemID then return false end
        if group.timestamp ~= nil and not Integer(group.timestamp) then return false end
        if group.elapsed ~= nil and (not Utils:IsFiniteNumber(group.elapsed) or group.elapsed < 0) then return false end
        if group.unitPrice ~= nil and not Integer(group.unitPrice) then return false end
        if group.priceSource ~= nil and type(group.priceSource) ~= "string" then return false end
        if group.priceMetric ~= nil and type(group.priceMetric) ~= "string" then return false end
        local quests,quest=0,nil
        for id,value in pairs(group.questIDs) do
            if not Integer(id) or id < 1 or value ~= true then return false end
            quests,quest=quests+1,id
        end
        if group.questCount ~= quests or group.questID ~= (quests == 1 and quest or nil) then return false end
        for source,value in pairs(group.sources) do
            if type(source) ~= "string" or value ~= true then return false end
        end
        local key=self:Key(group)
        if keys[key] or group.id ~= "gold:"..key then return false end
        keys[key],count=true,count+1
        local parts=0
        for partIndex,part in pairs(group.valuations) do
            if not Integer(partIndex) or partIndex < 1 or partIndex > #group.valuations
                or type(part) ~= "table" or not Integer(part.quantity) or part.quantity < 1
                or (part.unitPrice ~= nil and not Integer(part.unitPrice))
                or (part.priceSource ~= nil and type(part.priceSource) ~= "string")
                or (part.priceMetric ~= nil and type(part.priceMetric) ~= "string")
                or (part.acquired ~= nil and type(part.acquired) ~= "boolean") then return false end
            parts=parts+1
        end
        if parts ~= #group.valuations then return false end
    end
    return count == #groups
end
