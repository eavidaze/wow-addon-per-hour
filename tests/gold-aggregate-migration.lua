-- TEMPORARY regression suite for GoldAggregateMigration.lua; remove with that module.
return function(t,fresh)
    local equal=t.equal
    fresh(); PerHour.Session:Start(); t.tick(60)
    t.gold.items[901]={price=100}
    t.event("CHAT_MSG_LOOT",string.format(LOOT_ITEM_SELF_MULTIPLE,t.gold.link(901),2))
    PerHour.Session:Save()
    local checkpoint=t.copy(PerHourRevampSession)
    local original=t.copy(checkpoint.current.modules.Gold.history)
    local complete=t.finish()
    complete.goldGroups=nil; complete.events=t.copy(original)
    local limited=t.copy(complete); limited.id="limited"; limited.eventsLimited=true
    local expired=t.copy(complete); expired.id="expired"; expired.events=nil; expired.detailsExpired=true
    local mismatch=t.copy(complete); mismatch.id="mismatch"; mismatch.events[1].amount=100
    local pending=t.copy(complete); pending.id="frozen"
    pending.events[1].amount=0; pending.events[1].excluded=true
    pending.gold.items=0; pending.metrics.Gold.total=0; pending.metrics.Gold.incomplete=true
    local account=t.copy(PerHourRevampHistory)
    account.version=1
    local owner=account.characters[PerHour.Stores.Sessions.Character]
    owner.sessions={complete,limited,expired,mismatch,pending}
    account.characters["Other"]={name="Other",realm="Realm",sessions={t.copy(complete)}}
    checkpoint.version=1; checkpoint.current.modules.Gold.version=1
    checkpoint.current.modules.Gold.ignored=nil
    t.fresh(checkpoint,nil,account,true)
    local store=PerHour.Stores.Sessions
    local records=store:GetHistory()
    equal(store.Data.version,2,"the current-session container upgrades once to v2")
    equal(store.Account.version,2,"the account archive upgrades once to v2")
    equal(store.Data.current.modules.Gold.version,2,"the active full ledger upgrades to the new context")
    equal(PerHour.Modules.Gold.State.Element,200,"the active session preserves its original total")
    equal(#records,5,"migration preserves complete and summary-only sessions")
    equal(records[1].goldGroups[1].amount,200,"complete journals become exact item totals")
    equal(records[1].events,nil,"migration removes the old archive representation")
    equal(records[2].goldGroups,nil,"limited journals are not mistaken for complete aggregates")
    equal(records[2].metrics.Gold.total,200,"limited history preserves its original summary")
    equal(records[2].eventsLimited,nil,"legacy retention flags are removed")
    equal(records[3].goldGroups,nil,"expired history remains summary-only")
    equal(records[4].goldGroups,nil,"mismatched totals cannot enable unsafe item edits")
    equal(records[5].goldGroups[1].excluded,true,"frozen unknown prices remain excluded")
    equal(store:GetHistory("Other")[1].goldGroups[1].quantity,2,"migration covers other characters too")
    equal(store:SetGoldIncluded(records[1],901,1,false),true,"migrated complete sessions support item exclusion")
    equal(records[1].metrics.Gold.total,0,"migrated aggregates drive the whole-session total")
    equal(store:SetGoldIncluded(records[2],901,1,false),false,"summary-only sessions reject item edits")
    local converted=t.copy(store.Account)
    t.fresh(nil,nil,converted,false)
    equal(PerHour.Stores.Sessions:GetHistory()[1].metrics.Gold.total,0,"a second login does not repeat migration or reset choices")

    -- A malformed old journal must fall back to a summary without aborting login.
    converted.version=1
    converted.characters[PerHour.Stores.Sessions.Character].sessions[1].events={"broken event"}
    converted.characters[PerHour.Stores.Sessions.Character].sessions[1].goldGroups=nil
    t.fresh(nil,nil,converted,false)
    equal(#PerHour.Stores.Sessions:GetHistory(),5,"one malformed old journal does not block the archive")
end
