return function(t)
    local equal, event, fixture = t.equal, t.event, t.fixture
    local sequence = 0
    local function fresh(id, options)
        t.fresh()
        fixture.items[id] = options or {price=25,class=15}
        fixture.bags[1] = {id=id,count=10}
        if fixture.items[id].class == 6 then fixture.ammo=id end
        PerHour.Session:Start()
        return PerHour.Modules.Gold
    end
    local function sent(spell)
        sequence=sequence+1
        local guid="consumption-"..sequence
        event("UNIT_SPELLCAST_SENT","player","",guid,spell)
        return guid
    end
    local function succeed(spell,guid) event("UNIT_SPELLCAST_SUCCEEDED","player",guid,spell) end
    local function remove(quantity)
        fixture.bags[1].count=fixture.bags[1].count-(quantity or 1)
        event("BAG_UPDATE_DELAYED")
    end
    local cases={
        {23028,17020}, -- Mage buff
        {130,17056},{3561,17031},{10059,17032},
        {21562,17028},{21564,17029},{27681,17029},{27683,17029},{1706,17056},
        {21849,17021},{21850,17026},{20484,17034},{20739,17035},{20742,17036},{20747,17037},{20748,17038},
        {25898,21177},{25918,21177},{19752,17033},
        {1856,5140},{1857,5140},{2094,5530},
        {20608,17030},{131,17057},{546,17058},
        {1122,5565},{18540,16583},
    }
    for _,case in ipairs(cases) do
        for _,bagFirst in ipairs({false,true}) do
            local gold=fresh(case[2])
            local guid=sent(case[1])
            if bagFirst then remove() end
            succeed(case[1],guid)
            if not bagFirst then remove() end
            equal(gold.State.Element,-25,"class reagent expense requires successful use and loss: "..case[1])
            equal(gold.State.History[1].quantity,1,"one observed reagent is charged")
            succeed(case[1],guid); event("BAG_UPDATE_DELAYED")
            equal(#gold.State.History,1,"duplicate cast/bag events never charge twice")
        end
    end

    -- Missing a reagent Use spell is expected; no bag loss means no expense,
    -- including Reagent Economy, free casts and reusable class tools.
    for _,case in ipairs(cases) do
        local gold=fresh(case[2])
        succeed(case[1],sent(case[1])); t.tick(3)
        equal(gold.State.Element,0,"free class ability does not charge a reagent: "..case[1])
        local guid=sent(case[1])
        event("UNIT_SPELLCAST_FAILED","player",guid,case[1]); remove()
        equal(gold.State.Element,0,"failed class ability never establishes consumption")
    end

    local gold=fresh(17020)
    fixture.spells[23028],fixture.spells[1234567]="Brilho Arcano","Brilho Arcano"
    succeed(1234567,sent(1234567)); remove()
    equal(gold.State.Element,-25,"new ranks/overrides use native localized ability names")

    -- Food can be a raw crafting material rather than a player consumable.
    for _,class in ipairs({0,7}) do
        gold=fresh(901,{price=40,class=class,petFood=true,spell=9901})
        fixture.items[902]={price=100,class=7}
        fixture.bags[2]={id=902,count=3}
        event("BAG_UPDATE_DELAYED")
        succeed(6991,sent(6991)); remove()
        equal(gold.State.Element,-40,"feeding a pet charges the actual food for item class "..class)
        equal(gold.State.History[1].itemID,901,"Feed Pet identifies the edible item")
        succeed(9901,sent(9901)); remove()
        equal(gold.State.Element,-80,"direct consumption uses the same expense accounting")
    end
    gold=fresh(901,{price=40,class=7,petFood=false})
    succeed(6991,sent(6991)); remove()
    equal(gold.State.Element,0,"Feed Pet cannot charge unrelated nonfood losses")
    gold=fresh(901,{price=40,class=7,petFood=true})
    fixture.items[902]={price=100,class=7,petFood=true}
    fixture.bags[2]={id=902,count=3}; event("BAG_UPDATE_DELAYED")
    succeed(6991,sent(6991)); fixture.bags[2].count=2; remove()
    equal(gold.State.Element,0,"ambiguous food losses do not invent a feeding expense")

    -- Each successful ranged action can consume one equipped projectile;
    -- several actions may precede a single delayed bag notification.
    for _,spell in ipairs({75,3018,3044,14287,20904,2643,14290,13555,14280,14277,5116,14295}) do
        for _,bagFirst in ipairs({false,true}) do
            gold=fresh(2512,{price=2,class=6})
            local guid=sent(spell)
            if bagFirst then remove() end
            succeed(spell,guid)
            if not bagFirst then remove() end
            equal(gold.State.Element,-2,"shot charges equipped ammunition: "..spell)
        end
    end
    gold=fresh(2516,{price=3,class=6})
    local first,second=sent(75),sent(75)
    succeed(75,first); succeed(75,second); remove(2)
    equal(gold.State.Element,-6,"batched bullet losses charge each successful shot")
    equal(#gold.State.History,2,"consecutive shots keep separate confirmed expenses")
    succeed(75,first); succeed(75,second); remove()
    equal(gold.State.Element,-6,"out-of-order duplicate shot GUIDs cannot charge later losses")
    gold=fresh(2512,{price=2,class=6})
    local auto,arcane=sent(75),sent(3044)
    succeed(75,auto); succeed(3044,arcane); remove()
    equal(gold.State.Element,-2,"overlapping abilities cannot spend the same projectile twice")
    t.tick(3); remove()
    equal(gold.State.Element,-2,"expired shot evidence cannot charge unrelated later losses")

    gold=fresh(17020)
    local first,second=sent(23028),sent(23028)
    succeed(23028,first); succeed(23028,second); remove(2)
    equal(gold.State.Element,-50,"batched reagent casts are not overwritten by spell ID")
    gold=fresh(17020)
    succeed(99999,sent(99999)); remove()
    equal(gold.State.Element,0,"ordinary spells and crafting do not charge arbitrary inventory losses")

    gold=fresh(2512,{price=2,class=6})
    fixture.bags[1].count=1; event("BAG_UPDATE_DELAYED")
    fixture.bags[1],fixture.ammo=nil,nil
    succeed(75,"last-arrow")
    equal(gold.State.Element,-2,"the final projectile is charged even after its equipped slot empties")
    gold=fresh(2512,{price=2,class=6})
    succeed(75,nil); succeed(75,nil); remove(2)
    equal(gold.State.Element,-4,"auto shots without cast GUIDs remain separate uses")
    gold=fresh(17020)
    event("UNIT_SPELLCAST_START","player","start-without-sent",23028)
    remove(); succeed(23028,"start-without-sent")
    equal(gold.State.Element,-25,"cast start can provide a baseline without SENT")
    gold=fresh(2512,{price=2,class=6})
    succeed(75,sent(75)); remove(4)
    equal(gold.State.Element,-2,"one shot cannot authorize unrelated excess ammo losses")

    for _,class in ipairs({0,7}) do
        gold=fresh(901,{price=40,class=class,spell=9901})
        succeed(9901,sent(9901)); remove()
        equal(gold.State.Element,-40,"direct use handles consumables and engineering items")
    end

    -- Native self-resurrection is observed passively and also needs a revival.
    for _,bagFirst in ipairs({false,true}) do
        gold=fresh(17030)
        fixture.dead=true
        C_DeathInfo.UseSelfResurrectOption(Enum.SelfResurrectOptionType.Spell,21169)
        if bagFirst then remove() end
        equal(gold.State.Element,0,"self-resurrection intent alone is not an expense")
        fixture.dead=false; event("PLAYER_ALIVE")
        if not bagFirst then remove() end
        equal(gold.State.Element,-25,"successful Reincarnation charges the consumed Ankh")
        event("PLAYER_UNGHOST"); event("BAG_UPDATE_DELAYED")
        equal(#gold.State.History,1,"revival notifications cannot duplicate an Ankh expense")
    end
    gold=fresh(17030)
    fixture.dead=true; C_DeathInfo.UseSelfResurrectOption(Enum.SelfResurrectOptionType.Spell,21169)
    event("PLAYER_ALIVE"); remove()
    equal(gold.State.Element,0,"failed self-resurrection cannot charge an Ankh")
    t.tick(3)
    equal(next(gold.State.Casts),nil,"failed self-resurrection releases its evidence after two seconds")
    gold=fresh(17030)
    fixture.dead=true; C_DeathInfo.UseSelfResurrectOption(Enum.SelfResurrectOptionType.Spell,21169)
    fixture.dead=false; event("PLAYER_ALIVE"); t.tick(3)
    equal(gold.State.Element,0,"free Reincarnation does not create a speculative expense")

    -- Transfers, purchases and lifecycle boundaries apply to every new route.
    for _,spell in ipairs({23028,75,6991}) do
        local id=spell==23028 and 17020 or (spell==75 and 2512 or 901)
        local options={price=25,class=spell==75 and 6 or 0,petFood=spell==6991}
        for _,context in ipairs({{"MERCHANT_SHOW","MERCHANT_CLOSED"},{"TRADE_SHOW","TRADE_CLOSED"},
            {"MAIL_SHOW","MAIL_CLOSED"},{"BANKFRAME_OPENED","BANKFRAME_CLOSED"}}) do
            gold=fresh(id,options)
            local guid=sent(spell)
            event(context[1]); succeed(spell,guid); remove(); event(context[2])
            fixture.money=fixture.money-500; event("PLAYER_MONEY")
            equal(gold.State.Element,0,"external transactions never count as consumption")
        end
        gold=fresh(id,options)
        event("MERCHANT_SHOW")
        fixture.money=fixture.money-500; event("PLAYER_MONEY")
        fixture.bags[1].count=fixture.bags[1].count+10; event("BAG_UPDATE_DELAYED")
        event("MERCHANT_CLOSED")
        equal(gold.State.Element,0,"buying supplies never creates an expense")
        succeed(spell,sent(spell)); remove()
        equal(gold.State.Element,-25,"purchased supplies are valued only when actually consumed")
        gold=fresh(id,options)
        local guid=sent(spell)
        PerHour.Session:Pause(); remove(); succeed(spell,guid); PerHour.Session:Resume()
        succeed(spell,guid)
        equal(gold.State.Element,0,"paused consumption cannot leak through resume")
        gold=fresh(id,options)
        guid=sent(spell)
        event("UNIT_SPELLCAST_SUCCEEDED","party1",guid,spell); remove()
        equal(gold.State.Element,0,"other units cannot establish player item expenses")
    end

    -- New expenses keep the existing session FIFO and saved schema unchanged.
    gold=fresh(17020)
    event("CHAT_MSG_LOOT",string.format(LOOT_ITEM_SELF_MULTIPLE,fixture.link(17020),2))
    fixture.items[17020].price=100
    succeed(23028,sent(23028)); remove()
    equal(gold.State.History[2].amount,-25,"reagents reuse their recorded acquisition value")
    gold:SetIncluded(17020,-1,false)
    equal(gold.State.Element,50,"expense exclusion also applies to class reagents")
    gold:SetIncluded(17020,-1,true)
    event("PLAYER_LOGOUT")
    t.login(t.copy(PerHourRevampSession),0)
    gold=PerHour.Modules.Gold
    equal(gold.State.Element,25,"new expenses restore without a data migration")
    equal(gold.State.Partial==true,false,"new expense journal remains valid after reload")

    gold=fresh(17020,{price=25,class=15,available=false})
    succeed(23028,sent(23028)); remove()
    equal(gold.State.History[1].pending,true,"uncached reagent prices remain pending after confirmed use")
    fixture.items[17020].available=true; event("GET_ITEM_INFO_RECEIVED",17020,true)
    equal(gold.State.Element,-25,"late reagent prices settle the original consumption")

    gold=fresh(6265,{price=0,class=15})
    succeed(697,sent(697)); remove()
    equal(#gold.State.History,0,"known zero-value Soul Shards do not fabricate a monetary expense")

    gold=fresh(17020)
    fixture.questID,fixture.requiredItems=6001,{{id=17020,quantity=1}}
    event("QUEST_PROGRESS")
    succeed(23028,sent(23028)); event("QUEST_TURNED_IN",6001,0,0); remove()
    equal(gold.State.Element,-25,"quest and cast evidence cannot charge the same reagent loss twice")
end
