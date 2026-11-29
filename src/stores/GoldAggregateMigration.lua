-- TEMPORARY: v1 event archives -> v2 complete Gold aggregates.
-- Removal: delete this file, its stores/Init.xml entry and the marked call in
-- SessionStore:Init. No other runtime code reads v1 archives. See docs/stores.md.
local Migration={}
PerHour.GoldAggregateMigration=Migration

local function ConvertRecord(record)
    if type(record) ~= "table" then return end
    local groups
    if not record.eventsLimited and not record.detailsExpired and type(record.events) == "table" then
        local ok,result=pcall(function()
            local count=0
            for index,entry in pairs(record.events) do
                if type(index) ~= "number" or index < 1 or index ~= math.floor(index) or index > #record.events
                    or type(entry) ~= "table" then return end
                count=count+1
            end
            if count ~= #record.events then return end
            local built=PerHour.GoldGroups:Build(record.events)
            if not PerHour.GoldGroups:Validate(built) then return end
            local summary,total=PerHour.GoldGroups:Summary(built)
            if total ~= record.metrics.Gold.total or summary.coins ~= record.gold.coins
                or summary.items ~= record.gold.items or summary.expenses ~= record.gold.expenses then return end
            return built
        end)
        if ok then groups=result end
    end
    -- Incomplete/expired journals keep their original summary, never partial aggregates.
    record.goldGroups=groups
    record.events,record.eventsLimited=nil,nil
end

function Migration:Upgrade(session,history)
    if type(session) == "table" and session.version == 1 then
        local checkpoint=session.current
        if type(checkpoint) == "table" then
            ConvertRecord(checkpoint.record)
            local context=type(checkpoint.modules) == "table" and checkpoint.modules.Gold
            if type(context) == "table" and context.version == 1 then
                -- The active context retains its FULL journal for FIFO and pending prices.
                context.version,context.ignored=2,{}
            end
        end
        session.version=2
    end
    if type(history) == "table" and history.version == 1 then
        for _,owner in pairs(type(history.characters) == "table" and history.characters or {}) do
            if type(owner) == "table" and type(owner.sessions) == "table" then
                for _,record in pairs(owner.sessions) do ConvertRecord(record) end
            end
        end
        history.version=2
    end
    return session,history
end
