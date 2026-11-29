return function(t,fresh)
    local equal,near,event=t.equal,t.near,t.event
    local function loot(id,quantity,link)
        event("CHAT_MSG_LOOT",string.format(LOOT_ITEM_SELF_MULTIPLE,link or t.gold.link(id),quantity))
    end
    local function row(panel,id)
        local found
        panel.ScrollBox:ForEachFrame(function(frame)
            if frame.Data.event and frame.Data.event.itemID == id then found=frame end
        end)
        return assert(found,"expected item row")
    end
    local casts=0
    local function use()
        casts=casts+1
        local cast="potion:"..casts
        event("UNIT_SPELLCAST_SENT","player","",cast,9901)
        event("UNIT_SPELLCAST_SUCCEEDED","player",cast,9901)
        t.gold.bags[1].count=t.gold.bags[1].count-1
        event("BAG_UPDATE_DELAYED")
    end
    fresh()
    t.gold.items[901]={price=100,spell=9901}; t.gold.bags[1]={id=901,count=3}
    local session=PerHour.Session
    session:Start(); loot(901,2)
    loot(901,1,t.gold.link(901):gsub("item:901:","item:901:9:"))
    event("CHAT_MSG_MONEY","You loot 1 Silver"); use(); t.tick(60)
    local panels,gold=PerHour.SessionPanels,PerHour.Modules.Gold
    panels:ShowCurrent()
    equal(gold.State.Element,300,"income, coins and consumption form the original net")
    local incoming=row(panels.Details,901)
    equal(incoming.Body.Count:GetText(),"3","variants appear as one item type")
    equal(incoming.Body.Include:GetChecked(),true,"items initially participate in Gold")
    incoming.Body.Include:Click(); t.tick(0)
    equal(gold.State.Element,0,"unchecking income removes every occurrence, including variants")
    incoming=row(panels.Details,901)
    equal(incoming.Body.Include:GetChecked(),false,"ignored items remain visible for restoration")
    equal(incoming.Body:GetAlpha(),0.5,"ignored rows are dimmed")
    equal(incoming.Body.Value:GetText(),"0g 3s 0c","ignored rows retain their recorded value")
    equal(panels.Details.TableHeaderRows[1].value,"Sum: 0g 1s 0c","Income sum excludes the ignored item but retains coins")
    t.gold.bags[1].count=t.gold.bags[1].count+2; loot(901,2)
    event("BAG_UPDATE_DELAYED")
    equal(gold.State.Element,0,"future income follows the session's ignored choice")
    use()
    equal(gold.State.Element,-100,"ignored receipts still fund FIFO consumption at their recorded price")
    panels.Details.Tabs.Buttons.Expenses:Click()
    row(panels.Details,901).Body.Include:Click(); t.tick(0)
    equal(gold.State.Element,100,"ignoring expenses is independent from ignoring income")
    equal(session:GetSnapshot(false).gold.expenses,0,"composition excludes ignored expenses")
    session:Pause()
    local saved=t.copy(PerHourRevampSession)
    t.reload(saved,0)
    session,gold,panels=PerHour.Session,PerHour.Modules.Gold,PerHour.SessionPanels
    equal(gold.State.Element,100,"ignored choices survive reload with coherent validation")
    equal(gold.State.Disabled,nil,"valid ignored totals do not disable the Gold ledger")
    equal(session.Current.paused,true,"editing Gold does not change the pause choice")
    session:Resume(); t.gold.items[901].price=999; use()
    equal(gold.State.Element,100,"future expenses stay ignored after reload")
    local id=session.Current.id
    equal(session:SetGoldIncluded(id,901,1,true),true,"income can be restored after reload")
    equal(gold.State.Element,600,"restoration uses saved prices instead of the current quote")
    equal(session:SetGoldIncluded(id,901,-1,true),true,"expenses can be restored independently")
    equal(gold.State.Element,300,"restored expenses use their original FIFO allocations")
    near(gold.State.ElementPerHour,18000,"the overall Gold rate follows the adjusted total")
    equal(session:SetGoldIncluded(id,nil,1,false),false,"non-item sources cannot be toggled as item types")
    session:SetGoldIncluded(id,901,1,false)
    local record=t.finish()
    local store=PerHour.Stores.Sessions
    record=store:GetHistory()[1]
    equal(record.metrics.Gold.total,-200,"Finish preserves the effective result")
    equal(record.events,nil,"archives retain aggregates rather than raw Gold events")
    equal(record.goldGroups[1].eventCount > 0,true,"archives retain occurrence counts")
    panels:ShowDetails(record,false)
    row(panels.Details,901).Body.Include:Click(); t.tick(0)
    equal(record.metrics.Gold.total,300,"archived income can be restored from saved aggregates")
    equal(record.gold.items,500,"archive composition updates with the result")
    panels.Details.Tabs.Buttons.Expenses:Click()
    row(panels.Details,901).Body.Include:Click(); t.tick(0)
    equal(record.metrics.Gold.total,600,"archived expense exclusions increase net Gold")
    equal(store:IsRecord(record),true,"edited archives remain internally coherent")
    session:Start(); t.tick(60); t.finish()
    panels:ShowHistory()
    local second=store:GetHistory()[1]
    panels.Selected={[record.id]=record,[second.id]=second}; panels:ShowComparison()
    equal(panels.Comparison.Rows[2].values[2],"3.6 g/h","comparison uses adjusted archived Gold")
    panels:SetGoldIncluded(record.id,901,1,false); t.tick(0)
    equal(panels.Comparison.Rows[2].values[2],"0.6 g/h","open comparison refreshes when an item is excluded")
    local historyRow
    panels.History.ScrollBox:ForEachFrame(function(frame) if frame.Data.record == record then historyRow=frame end end)
    equal(historyRow.Body.Result:GetText(),"1s","History refreshes the adjusted net total")
    panels:SetGoldIncluded(record.id,901,1,true); t.tick(0)
    local account=t.copy(PerHourRevampHistory)
    t.fresh(nil,nil,account,false)
    record=PerHour.Stores.Sessions:GetHistory()[2]
    equal(record.metrics.Gold.total,600,"archived choices survive a fresh login")
    equal(PerHour.Modules.Gold.State.Element,0,"editing archives never affects the next session")
    panels=PerHour.SessionPanels; panels:ShowDetails(record,false)
    PerHour.Stores.Sessions:Delete(record)
    equal(panels:SetGoldIncluded(record.id,901,1,false),false,"stale controls cannot edit a deleted archive")

    fresh(); session=PerHour.Session; session:Start()
    t.gold.items[901]={price=100,available=false}; loot(901,2)
    session:SetGoldIncluded(session.Current.id,901,1,false)
    session:Pause(); saved=t.copy(PerHourRevampSession)
    t.reload(saved,0,{autoReply=false})
    session=PerHour.Session; gold=PerHour.Modules.Gold
    equal(session:SetGoldIncluded(session.Current.id,901,1,true),false,"verification blocks edits until the saved ledger is restored")
    t.gold.items[901].available=true
    event("TIME_PLAYED_MSG",t.playedTime(),0)
    equal(gold.State.Element,0,"pending prices resolve without reintroducing ignored income")
    session:SetGoldIncluded(session.Current.id,901,1,true)
    equal(gold.State.Element,200,"restoring settled pending income includes it exactly once")

    fresh(); session=PerHour.Session; session:Start()
    t.gold.items[901]={price=100,available=false}; loot(901,1)
    session:SetGoldIncluded(session.Current.id,901,1,false)
    record=t.finish()
    equal(record.metrics.Gold.incomplete,true,"Finish preserves unknown-price provenance even when ignored")
    equal(record.metrics.Gold.pendingCount,1,"frozen price warnings survive later restoration")
    record=PerHour.Stores.Sessions:GetHistory()[1]
    PerHour.Stores.Sessions:SetGoldIncluded(record,901,1,true)
    t.gold.items[901].available=true; event("GET_ITEM_INFO_RECEIVED",901,true)
    equal(record.metrics.Gold.total,0,"restoring a frozen unknown price never queries or accepts a late quote")

    fresh(); session=PerHour.Session; session:Start(); t.gold.items[901]={price=1}
    for _=1,1002 do loot(901,1) end
    equal(session:GetSnapshot(true).goldGroups[1].quantity,1002,"live Details covers all occurrences beyond 1,000")
    session:SetGoldIncluded(session.Current.id,901,1,false)
    equal(PerHour.Modules.Gold.State.Element,0,"all 1,002 occurrences are removed from the metric")
    t.finish()
    store=PerHour.Stores.Sessions; record=store:GetHistory()[1]
    for _=1,21 do session:Start(); t.finish() end
    equal(record.detailsExpired,true,"reputation details eventually expire")
    equal(store:SetGoldIncluded(record,901,1,true),true,"Gold aggregates remain editable after detail expiry")
    equal(record.metrics.Gold.total,1002,"restoring an older session recovers its complete total")
end
