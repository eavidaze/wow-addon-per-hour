return function(t, fresh)
    local equal, event, fixture = t.equal, t.event, t.gold
    local calls
    local function setup()
        fresh()
        calls = { tsm = 0, auctionator = 0, convert = 0 }
        TSM_API = {
            ToItemString = function() calls.convert = calls.convert + 1; return "i:901" end,
            GetCustomPriceValue = function() calls.tsm = calls.tsm + 1; return 100 end,
        }
        Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function()
            calls.auctionator = calls.auctionator + 1
            return 200
        end } } }
        fixture.items[901] = { price = 10, spell = 9001 }
        fixture.bags[1] = { id = 901, count = 10 }
        return PerHour.Modules.Gold, PerHour.Session, PerHour.Stores.Settings
    end
    local function marketCalls() return calls.tsm + calls.auctionator + calls.convert end
    local function loot(id, count)
        event("CHAT_MSG_LOOT", string.format(LOOT_ITEM_SELF_MULTIPLE, fixture.link(id), count))
    end
    local function consume(index)
        event("UNIT_SPELLCAST_SUCCEEDED", "player", "vendor-" .. index, 9001)
        fixture.bags[1].count = fixture.bags[1].count - 1
        event("BAG_UPDATE_DELAYED")
    end
    local function deliver(quantity)
        fixture.questID, fixture.requiredItems = 5001, { { id = 901, quantity = quantity } }
        event("QUEST_PROGRESS")
        fixture.bags[1].count = fixture.bags[1].count - quantity
        event("QUEST_TURNED_IN", 5001, 0, 0)
        event("BAG_UPDATE_DELAYED")
    end

    fresh()
    local settings, panel = PerHour.Stores.Settings, PerHour.SettingsPanel
    equal(settings:GetVendorPricesOnly(), false, "existing and new preferences default to automatic pricing")
    equal(PerHourRevampSettings.vendorPricesOnly, nil, "reading the default does not rewrite existing preferences")
    panel:Show()
    equal(panel.Frame.Fields[4].TitleText:GetText(), "Gold", "Gold settings appear between Experience and Reputation")
    panel.Frame.Fields[4].Toggle:Click()
    equal(panel.VendorPricesOnly:GetValue(), false, "vendor checkbox defaults off")
    panel.VendorPricesOnly.Control:Click()
    equal(settings:GetVendorPricesOnly(), true, "native checkbox stores the preference")
    local tooltip = SettingsTooltip
    SettingsTooltip = GameTooltip
    panel.VendorPricesOnly.Control.tooltipFunc()
    equal(GameTooltip.singleLines[1]:find("Recorded prices stay unchanged", 1, true) ~= nil, true,
        "tooltip explains that the choice preserves recorded prices")
    SettingsTooltip = tooltip
    t.progress({ level = 60, xp = 0, maximum = 0 })
    event("PLAYER_XP_UPDATE", "player"); t.tick(0)
    equal(panel.VendorPricesOnly:IsVisible(), true, "Gold preference remains available at maximum level")
    local preferences = t.copy(PerHourRevampSettings)
    fresh(); t.fresh(nil, preferences)
    equal(PerHour.Stores.Settings:GetVendorPricesOnly(), true, "saved character preference survives login")
    fresh()
    equal(PerHour.Stores.Settings:GetVendorPricesOnly(), false, "another character's empty preferences keep the default")

    local gold, session
    gold, session, settings = setup()
    session:Start(); loot(901, 2)
    equal(gold.State.Element, 200, "automatic pricing starts with TSM priority")
    PerHour.SettingsPanel:Show()
    panel = PerHour.SettingsPanel
    panel.Frame.Fields[4].Toggle:Click()
    panel.VendorPricesOnly.Control:Click()
    equal(gold.State.Element, 200, "enabling vendor mode does not reprice previous receipts")
    local before = marketCalls()
    loot(901, 3)
    equal(gold.State.Element, 230, "new receipts use vendor immediately within the same session")
    equal(marketCalls(), before, "vendor receipt bypasses optional market APIs")
    panel.VendorPricesOnly.Control:Click()
    loot(901, 1)
    equal(gold.State.Element, 330, "switching back to automatic also takes effect immediately")
    equal(gold.State.History[1].priceSource, "tsm", "first receipt keeps its market provenance")
    equal(gold.State.History[2].priceSource, "vendor", "second receipt keeps its vendor provenance")
    equal(gold.State.History[3].priceSource, "tsm", "third receipt returns to market valuation")
    panel.VendorPricesOnly.Control:Click()
    before = marketCalls()
    consume(1); consume(2); consume(3)
    equal(gold.State.Element, 120, "consumption reuses mixed acquisition values without repricing")
    equal(gold.State.History[4].amount, -100, "previously acquired market-priced unit keeps its cost in vendor mode")
    equal(gold.State.History[6].amount, -10, "vendor-priced unit keeps its original cost")
    deliver(5)
    equal(gold.State.Element, -20, "quest delivery combines FIFO values and vendor-priced old stock")
    equal(gold.State.History[7].valuations[3].priceSource, "vendor", "unmatched old stock uses the current choice")
    equal(marketCalls(), before, "vendor mode does not query market APIs for acquired or old-stock expenses")
    fixture.items[902] = { price = 0, class = 7 }
    loot(902, 1)
    equal(#gold.State.History, 7, "known zero vendor value is omitted even when market prices exist")
    fixture.items[903] = { price = 7, available = false }
    loot(903, 2)
    equal(gold.State.History[8].pending, true, "missing native data remains pending in vendor mode")
    settings:SetVendorPricesOnly(false)
    fixture.items[903].available = true
    event("GET_ITEM_INFO_RECEIVED", 903, true)
    equal(gold.State.Element, -6, "pending receipt retains the vendor choice active at acceptance")
    equal(marketCalls(), before, "later preference changes do not send pending vendor receipts to market APIs")
    local id = session.Current.id
    session:Pause()
    panel:Refresh()
    panel.VendorPricesOnly.Control:Click()
    session:Resume()
    loot(901, 1)
    equal(gold.State.Element, 4, "a choice made while paused applies immediately after resume")
    equal(session.Current.id, id, "price changes never require a new session")
    PerHour.SessionPanels:ShowCurrent()
    equal(PerHour.SessionPanels.Details.Notice:GetText():find("Recorded item prices stay fixed", 1, true) ~= nil, true,
        "Details describes mixed recorded prices without claiming a single provider")
    t.finish()
    local record = PerHour.Stores.Sessions:GetHistory()[1]
    before = record.metrics.Gold.total
    settings:SetVendorPricesOnly(false)
    PerHour.SessionPanels:RefreshDetails()
    equal(record.metrics.Gold.total, before, "preference changes cannot reprice archived history")

    -- Pending receipts and expense parts remember the choice at each accepted event.
    gold, session, settings = setup()
    fixture.items[901].available = false
    session:Start(); loot(901, 5)
    settings:SetVendorPricesOnly(true)
    loot(901, 3); deliver(10)
    equal(#gold.State.History, 3, "mixed acquisitions and delivery wait for native data")
    settings:SetVendorPricesOnly(false)
    event("PLAYER_LOGOUT")
    local saved = t.copy(PerHourRevampSession)
    equal(saved.current.modules.Gold.history[1].vendorPricesOnly, false, "checkpoint retains automatic receipt choice")
    equal(saved.current.modules.Gold.history[2].vendorPricesOnly, true, "checkpoint retains vendor receipt choice")
    equal(saved.current.modules.Gold.history[3].vendorPricesOnly, true, "checkpoint retains old-stock expense choice")
    t.reload(saved, 0)
    gold = PerHour.Modules.Gold
    fixture.items[901].available = true
    event("ITEM_DATA_LOAD_RESULT", 901, true)
    equal(gold.State.Element, -20, "reload settles each pending receipt and expense using its original choice")
    equal(gold.State.History[1].amount, 500, "automatic pending acquisition settles at market value")
    equal(gold.State.History[2].amount, 30, "vendor pending acquisition settles at native value")
    equal(gold.State.History[3].amount, -550, "pending expense reuses both acquisition values plus vendor old stock")
    equal(calls.tsm, 1, "only the accepted automatic acquisition queries TSM")
    equal(calls.auctionator, 0, "pending vendor portions never query Auctionator")
    equal(saved.current.modules.Gold.history[1].pending, true, "settlement does not rewrite the checkpoint fixture")

    gold, session, settings = setup()
    fixture.items[901].available = false
    session:Start(); deliver(2)
    settings:SetVendorPricesOnly(true)
    event("PLAYER_LOGOUT")
    t.reload(t.copy(PerHourRevampSession), 0)
    fixture.items[901].available = true
    event("GET_ITEM_INFO_RECEIVED", 901, true)
    equal(PerHour.Modules.Gold.State.Element, -200, "pending old-stock expense retains automatic pricing after switching to vendor")

    -- Existing market-aware entries without a choice keep their original policy.
    gold, session, settings = setup()
    fixture.items[901].available = false
    session:Start(); loot(901, 1)
    event("PLAYER_LOGOUT")
    saved = t.copy(PerHourRevampSession)
    saved.current.modules.Gold.history[1].vendorPricesOnly = nil
    settings:SetVendorPricesOnly(true)
    t.reload(saved, 0)
    fixture.items[901].available = true
    event("GET_ITEM_INFO_RECEIVED", 901, true)
    equal(PerHour.Modules.Gold.State.Element, 100, "existing pending entry without a choice retains automatic pricing")
    equal(saved.current.modules.Gold.history[1].vendorPricesOnly, nil, "restore does not migrate the input checkpoint")
    saved.current.modules.Gold.history[1].vendorPricesOnly = "vendor"
    t.reload(saved, 0)
    equal(PerHour.Modules.Gold.State.Disabled, true, "invalid saved pricing choice isolates the damaged metric")
end
