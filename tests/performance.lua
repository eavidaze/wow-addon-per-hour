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
    C_Container.GetContainerNumSlots,C_Container.GetContainerItemInfo,C_Item.GetItemInfo=slots,info,itemInfo
    equal(PerHour.Modules.Gold.State.Disabled,nil,"item-data burst keeps Gold active")
    equal(scans,0,"42000 unrelated item-data events do not rescan bags")
    equal(reads,0,"unrelated item-data events do not read bag slots")
    equal(queries,0,"unrelated item-data events do not query carried item metadata")
    equal(#PerHour.Modules.Gold.State.History,0,"item-data burst does not fabricate income or expenses")
end
