return function(test)
    local equal, event, fixture = test.equal, test.event, test.fixture
    for _, itemEvent in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
        -- Carried items need their late spell metadata even without a pending price.
        test.fresh()
        fixture.items[901] = { price = 50, spell = 9001, available = false }
        fixture.bags[1] = { id = 901, count = 2 }
        PerHour.Session:Start()
        local gold = PerHour.Modules.Gold
        equal(gold.State.Inventory[901].spellID, nil, "uncached carried item starts without spell metadata")
        fixture.items[901].available = true
        event(itemEvent, 901, false)
        equal(gold.State.Inventory[901].spellID, nil, "failed item-data reply does not refresh inventory")
        event(itemEvent, 901, true)
        equal(gold.State.Inventory[901].spellID, 9001, "carried item metadata loads without a pending price")
        event("UNIT_SPELLCAST_SUCCEEDED", "player", "late-metadata", 9001)
        fixture.bags[1].count = 1
        event("BAG_UPDATE_DELAYED")
        equal(gold.State.Element, -50, "late spell metadata still allows confirmed consumption")

        -- Native count covers arrivals before BAG_UPDATE_DELAYED updates our snapshot.
        test.fresh()
        PerHour.Session:Start()
        gold = PerHour.Modules.Gold
        fixture.items[901] = { price = 50, spell = 9001 }
        fixture.bags[1] = { id = 901, count = 2 }
        equal(gold.State.Inventory[901], nil, "new arrival is absent from the previous snapshot")
        event(itemEvent, 901, true)
        test.tick(0)
        equal(gold.State.Inventory[901].count, 2, "item-data reply observes arrival before bag notification")
        equal(gold.State.Inventory[901].spellID, 9001, "early arrival retains consumable metadata")
        equal(gold.State.Element, 0, "item-data reply alone never creates farming income")
        event("UNIT_SPELLCAST_SUCCEEDED", "player", "early-arrival", 9001)
        fixture.bags[1].count = 1
        event("BAG_UPDATE_DELAYED")
        equal(gold.State.Element, -50, "newly observed item can be consumed before its first bag notification")

        -- Data replies do not change counts; native bag notifications own removals.
        fixture.bags = {}
        event(itemEvent, 901, true)
        equal(gold.State.Inventory[901].count, 1, "metadata reply does not replace bag evidence")
        event("BAG_UPDATE_DELAYED")
        equal(gold.State.Inventory[901], nil, "bag notification reconciles a departed tracked item")
        equal(gold.State.Element, -50, "unclassified removal does not invent a second expense")

        -- An immediate player action must flush discovery before matching its spell.
        test.fresh()
        PerHour.Session:Start()
        gold = PerHour.Modules.Gold
        fixture.items[901] = { price = 50, spell = 9001 }
        fixture.bags[1] = { id = 901, count = 2 }
        event(itemEvent, 901, true)
        event("UNIT_SPELLCAST_SENT", "player", "", "immediate-arrival", 9001)
        fixture.bags[1].count = 1
        event("UNIT_SPELLCAST_SUCCEEDED", "player", "immediate-arrival", 9001)
        test.tick(0)
        equal(gold.State.Element, -50, "arrival can be consumed before deferred discovery runs")
        equal(#gold.State.History, 1, "flushed discovery does not duplicate consumption")

        -- An accepted pending receipt can settle after the item has left the bags.
        test.fresh()
        fixture.items[901] = { price = 50, available = false }
        PerHour.Session:Start()
        gold = PerHour.Modules.Gold
        event("CHAT_MSG_LOOT", string.format(LOOT_ITEM_SELF_MULTIPLE, fixture.link(901), 3))
        equal(gold.State.History[1].pending, true, "uncached accepted receipt waits for item data")
        PerHour.Session:Pause()
        fixture.items[901].available = true
        event(itemEvent, 901, true)
        equal(gold.State.Element, 150, "pending receipt outside bags still settles while paused")
        equal(gold.State.PendingPrices[901], nil, "settled receipt clears its pending lookup")
        event(itemEvent, 901, true)
        equal(gold.State.Element, 150, "duplicate data reply does not count the receipt twice")
        equal(#gold.State.History, 1, "duplicate data reply does not add a receipt")
    end
end
