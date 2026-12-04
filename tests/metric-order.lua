return function(t, fresh)
    local equal = t.equal
    for _, level in ipairs({59, 60}) do
        fresh()
        t.progress({level=level, xp=0, maximum=level == 60 and 0 or 1000})
        t.faction(nil)
        local panel, dashboard, settings = PerHour.SettingsPanel, PerHour.Dashboard, PerHour.Stores.Settings
        -- Reproduce Reputation as Primary with Gold and Honor behind it.
        settings:Swap(1, 4)
        panel:Show(); t.tick(0)
        local preferred = table.concat(settings:GetOrder(), ",")
        local function checkOrder(expected, mode)
            local visible = mode == "focused" and 1 or mode == "extended" and 2 or #expected
            for index=1,4 do
                local field, display = panel.Positions[index], dashboard.Displays[index]
                equal(field:IsShown(), expected[index] ~= nil, "selectors contain only eligible metrics")
                equal(display:IsShown(), index <= visible, "layout uses the central metric composition")
                equal(rawget(display,"Metric"), index <= visible and expected[index] or nil, "hidden displays clear stale metric assignments")
                if expected[index] then
                    equal(field.Metric, expected[index], "selector identifies the displayed position")
                    equal(field.Control:GetText(), expected[index], "selector text matches its metric")
                    equal(#field.Control.menuDescription.items, #expected, "selector options exclude hidden metrics")
                end
            end
            if #expected >= 3 then
                equal(panel.Positions[3].Label:GetText(), #expected == 3 and "Tertiary" or "Tertiary upper",
                    "tertiary label follows the eligible metric count")
            end
        end
        checkOrder(level == 60 and {"Reputation", "Gold", "Honor"}
            or {"Reputation", "Gold", "Honor", "Experience"})
        equal(dashboard.Displays[1].Value:GetText(), "—", "missing faction never removes Primary or shows a false zero")
        equal(dashboard.Displays[1].Unit:GetText(), "rep/h", "unavailable Reputation retains its identifying unit")
        for _, mode in ipairs({"focused", "extended", "full"}) do
            panel.PanelType:SetValue(mode); t.tick(0)
            checkOrder(level == 60 and {"Reputation", "Gold", "Honor"}
                or {"Reputation", "Gold", "Honor", "Experience"}, mode)
        end
        if level == 60 then
            equal(select(5,dashboard.Displays[3]:GetPoint()),0,"Full centers its single tertiary without XP")
        end
        panel.Positions[1]:SetValue("Honor"); t.tick(0)
        local order = level == 60 and {"Honor", "Gold", "Reputation"}
            or {"Honor", "Gold", "Reputation", "Experience"}
        checkOrder(order)
        panel.ReputationField:SetValue(72); t.tick(0)
        checkOrder(order)
        equal(dashboard.Displays[3].Value:GetText(), "0", "selecting a faction fills its existing slot")
        t.faction(nil); t.tick(0)
        checkOrder(order)
        equal(dashboard.Displays[3].Value:GetText(), "—", "native faction removal keeps every slot")
        panel.Frame:Hide()
        t.faction({name="Stormwind", factionID=72, currentStanding=0}); t.tick(0)
        panel:Show(); t.tick(0)
        checkOrder(order)
        panel.Positions[1]:SetValue("Reputation"); t.tick(0)
        equal(table.concat(settings:GetOrder(), ","), preferred, "reordering restores the preference without rewriting hidden XP")
    end

    -- Character context must update without an active capture timer or visible dashboard.
    fresh()
    local panel, dashboard, settings = PerHour.SettingsPanel, PerHour.Dashboard, PerHour.Stores.Settings
    settings:SetSpeedometerEnabled(true); settings:SetEstimatesEnabled("Experience", true)
    panel:Show(); t.tick(0)
    local preferred = table.concat(settings:GetOrder(), ",")
    dashboard:Toggle()
    t.progress({level=60, xp=0, maximum=0}); t.event("PLAYER_LEVEL_UP",60); t.tick(0)
    equal(panel.ExperienceGroup:IsShown(),false,"level event updates Settings while idle with dashboard hidden")
    equal(panel.Positions[4]:IsShown(),false,"level event removes only XP's selector")
    equal(PerHour.Capture.Token,nil,"context updates need no capture timer")
    dashboard:Show()
    equal(dashboard.Displays[3]:IsShown(),true,"Full shows three metrics after a hidden level transition")
    equal(dashboard.Displays[4]:IsShown(),false,"Full has no stale fourth display")
    equal(dashboard.SpeedometerArea:IsShown(),false,"central XP eligibility hides the gauge")
    equal(dashboard.ExperienceEstimate:IsShown(),false,"central XP eligibility hides the estimate")
    equal(table.concat(settings:GetOrder(), ","),preferred,"level changes preserve the saved preference")
    PerHour.Session:Start(); PerHour.Session:Pause()
    t.progress({level=59, xp=100, maximum=1000}); t.event("PLAYER_LEVEL_UP",59); t.tick(0)
    equal(panel.ExperienceGroup:IsShown(),true,"paused context changes restore XP settings")
    equal(dashboard.Displays[4]:IsShown(),true,"paused Full restores four metrics")
    equal(dashboard.SpeedometerArea:IsShown(),true,"restoring XP restores the saved gauge preference")
    equal(dashboard.ExperienceEstimate:IsShown(),true,"restoring XP restores the saved estimate preference")
    equal(PerHour.Session.Current.paused,true,"context updates do not resume capture")

    local capped = PerHour.Session:GetSnapshot(false)
    equal(capped.startAtMaxLevel,true,"session start uses the central level rule")
    local rows = PerHour.ComparisonView:BuildRows(capped,capped)
    equal(rows[2].id,"compare:Gold","two capped sessions omit XP from comparison")
    local leveling = t.copy(capped)
    leveling.startLevel, leveling.startAtMaxLevel = 59, false
    rows = PerHour.ComparisonView:BuildRows(capped,leveling)
    equal(rows[2].id,"compare:Experience","comparison retains measured XP from a leveling session")

    -- Use the actual server cap, without baking level 60 into any consumer.
    local getMaximum = GetMaxPlayerLevel
    GetMaxPlayerLevel = function() return 70 end
    t.progress({level=60, xp=100, maximum=1000}); t.event("PLAYER_LEVEL_UP",60); t.tick(0)
    equal(panel.ExperienceGroup:IsShown(),true,"a level below the server cap retains XP settings")
    equal(dashboard.Displays[4]:IsShown(),true,"a level below the server cap retains all four metrics")
    t.progress({level=70, xp=0, maximum=0}); t.event("PLAYER_LEVEL_UP",70); t.tick(0)
    equal(panel.ExperienceGroup:IsShown(),false,"server cap changes reach Settings through the model")
    equal(dashboard.Displays[3]:IsShown(),true,"server cap changes leave three Full metrics")
    equal(dashboard.Displays[4]:IsShown(),false,"server cap changes hide XP in the dashboard")
    equal(PerHour.DetailsView:HasExperience(leveling),true,"live cap changes preserve historical XP")
    equal(PerHour.DetailsView:HasExperience(capped),false,"recorded max-level context survives server cap changes")
    GetMaxPlayerLevel = getMaximum
end
