return function(t,fresh)
    local equal=t.equal
    fresh()
    equal(PerHour.Capture.Token,nil,"no sampling timer before Start")
    PerHour.Session:Start()
    local original,calls=C_Container.GetContainerNumSlots,0
    C_Container.GetContainerNumSlots=function(...) calls=calls+1; return original(...) end
    t.tick(5)
    equal(calls,0,"ordinary timer sampling does not scan bags without evidence")
    PerHour.Dashboard:Toggle(); t.tick(5)
    equal(PerHour.Session.Current.duration,10,"hidden panel still advances shared clock")
    equal(PerHour.Dashboard.Frame:GetScript("OnUpdate"),nil,"dashboard has no per-frame polling")
    for _,module in pairs(PerHour.Modules) do equal(module.View.TrackerFrame:GetScript("OnUpdate"),nil,module.Name.." uses events and shared scheduler") end
    PerHour.Session:Pause(); t.tick(2)
    equal(PerHour.Capture.Token,nil,"paused session stops shared sampling timer")
    C_Container.GetContainerNumSlots=original

    -- The auction house can load thousands of unrelated items without a bag change.
    fresh()
    for slot=1,20 do
        local id=1000+slot
        t.gold.items[id]={price=10,class=7}
        t.gold.bags[slot]={id=id,count=1}
    end
    PerHour.Session:Start()
    local slots,info,itemInfo=C_Container.GetContainerNumSlots,C_Container.GetContainerItemInfo,C_Item.GetItemInfo
    local scans,reads,queries=0,0,0
    C_Container.GetContainerNumSlots=function(bag)
        if bag == 0 then scans=scans+1 end
        return slots(bag)
    end
    C_Container.GetContainerItemInfo=function(...)
        reads=reads+1
        return info(...)
    end
    C_Item.GetItemInfo=function(...)
        queries=queries+1
        return itemInfo(...)
    end
    for id=100000,120999 do
        t.event("GET_ITEM_INFO_RECEIVED",id,true)
        t.event("ITEM_DATA_LOAD_RESULT",id,true)
    end
    equal(PerHour.Modules.Gold.State.Disabled,nil,"item-data burst keeps Gold active")
    equal(scans,0,"42000 unrelated item-data events do not rescan bags")
    equal(reads,0,"unrelated item-data events do not read bag slots")
    equal(queries,0,"unrelated item-data events do not query carried item metadata")
    equal(#PerHour.Modules.Gold.State.History,0,"item-data burst does not fabricate income or expenses")
    for _,paused in ipairs({false,true}) do
        if paused then PerHour.Session:Pause() end
        scans,reads,queries=0,0,0
        for index=1,21000 do
            local id=1001+(index-1)%20
            t.event("GET_ITEM_INFO_RECEIVED",id,true)
            t.event("ITEM_DATA_LOAD_RESULT",id,true)
        end
        t.tick(0)
        equal(scans,0,"42000 cached carried-item replies do not scan bags, paused="..tostring(paused))
        equal(reads,0,"cached carried-item replies do not read bag slots")
        equal(queries,0,"cached carried-item replies do not reload resolved metadata")
    end
    C_Container.GetContainerNumSlots,C_Container.GetContainerItemInfo,C_Item.GetItemInfo=slots,info,itemInfo

    -- Missing metadata is loaded once per carried item, without scanning its peers.
    fresh()
    for slot=1,20 do
        local id=1000+slot
        t.gold.items[id]={price=10,spell=9000+slot,available=false}
        t.gold.bags[slot]={id=id,count=2}
    end
    PerHour.Session:Start()
    for _,item in pairs(t.gold.items) do item.available=true end
    scans,reads,queries=0,0,0
    C_Container.GetContainerNumSlots=function(bag)
        if bag == 0 then scans=scans+1 end
        return slots(bag)
    end
    C_Container.GetContainerItemInfo=function(...) reads=reads+1; return info(...) end
    C_Item.GetItemInfo=function(...) queries=queries+1; return itemInfo(...) end
    for index=1,21000 do
        local id=1001+(index-1)%20
        t.event("GET_ITEM_INFO_RECEIVED",id,true)
        t.event("ITEM_DATA_LOAD_RESULT",id,true)
    end
    t.tick(0)
    equal(scans,0,"late carried metadata never scans bags")
    equal(reads,0,"late metadata does not read bag slots")
    equal(queries,20,"42000 late metadata replies query each of 20 items once")
    equal(PerHour.Modules.Gold.State.Inventory[1001].spellID,9001,"late consumable spell remains available")
    C_Container.GetContainerNumSlots,C_Container.GetContainerItemInfo,C_Item.GetItemInfo=slots,info,itemInfo

    -- Several newly carried IDs can be discovered before one bag notification.
    fresh()
    PerHour.Session:Start()
    for slot=1,20 do
        local id=1000+slot
        t.gold.items[id]={price=10,class=7}
        t.gold.bags[slot]={id=id,count=1}
    end
    scans=0
    C_Container.GetContainerNumSlots=function(bag)
        if bag == 0 then scans=scans+1 end
        return slots(bag)
    end
    for index=1,100 do
        local id=1001+(index-1)%20
        t.event("GET_ITEM_INFO_RECEIVED",id,true)
        t.event("ITEM_DATA_LOAD_RESULT",id,true)
    end
    equal(scans,0,"arrival burst defers bag discovery")
    t.tick(0)
    equal(scans,1,"200 arrival replies share a single inventory scan")
    equal(PerHour.Modules.Gold.State.Inventory[1020].count,1,"coalesced discovery includes every arrival")
    t.event("BAG_UPDATE_DELAYED")
    equal(scans,2,"native bag updates still reconcile inventory")
    equal(PerHour.Modules.Gold.State.Element,0,"discovery never fabricates farming income")
    t.gold.items[2001]={price=10,class=7}
    t.gold.bags[1]={id=2001,count=1}
    t.event("GET_ITEM_INFO_RECEIVED",2001,true)
    t.event("BAG_UPDATE_DELAYED")
    scans=0
    t.tick(0)
    equal(scans,0,"native bag reconciliation supersedes queued discovery")
    equal(PerHour.Modules.Gold.State.Inventory[2001].count,1,"native notification retains the discovered arrival")

    t.gold.items[2002]={price=10,class=7}
    t.gold.bags[1]={id=2002,count=1}
    t.event("ITEM_DATA_LOAD_RESULT",2002,true)
    t.finish()
    PerHour.Session:Start()
    scans=0
    t.tick(0)
    equal(scans,0,"old discovery callbacks cannot scan a new session")
    C_Container.GetContainerNumSlots=slots
end
