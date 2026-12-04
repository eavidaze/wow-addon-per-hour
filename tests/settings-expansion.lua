return function(t, fresh)
    local equal = t.equal
    for _, level in ipairs({ 59, 60 }) do
        fresh()
        t.progress({ level=level, xp=0, maximum=level == 60 and 0 or 1000 })
        local panel = PerHour.SettingsPanel
        panel:Show(); t.tick(0)
        local frame = panel.Frame
        local groups = {}
        for _, group in ipairs(frame.Fields) do
            if group:IsShown() then groups[#groups+1] = group; group:SetCollapsed(false) end
        end
        t.tick(0)
        local fields = { panel.PanelType, panel.Rate, panel.ReputationField }
        for _, field in ipairs(panel.Positions) do
            if field:IsShown() then fields[#fields+1] = field end
        end
        local shownVersion, rectVersion, expected = 0, -1, {}
        for _, field in ipairs(fields) do
            local control = field.Control
            expected[field] = control:GetText()
            -- Native controls can initialize after their parent's OnShow. A
            -- refresh performed while hidden cannot restore their visible text.
            control:HookScript("OnShow", function()
                shownVersion = shownVersion + 1
                control:SetText("")
            end)
        end
        for _, field in ipairs({ panel.Duration, panel.Gauge, panel.Scale, panel.ExperienceEstimates,
            panel.VendorPricesOnly, panel.ReputationEstimates }) do
            field.Control:HookScript("OnShow", function() shownVersion = shownVersion + 1 end)
        end
        local updateRect = frame.ScrollFrame.UpdateScrollChildRect
        frame.ScrollFrame.UpdateScrollChildRect = function(scroll)
            rectVersion = shownVersion
            updateRect(scroll)
        end
        local width, height = frame:GetWidth(), frame:GetHeight()
        for cycle=1,3 do
            for _, group in ipairs(groups) do
                group:SetCollapsed(true); t.tick(0)
                group:SetCollapsed(false); t.tick(0)
                for _, field in ipairs(fields) do
                    if field:IsVisible() then
                        equal(field.Control:GetText(), expected[field], "expanded controls restore their selection without dragging")
                    end
                end
                equal(rectVersion, shownVersion, "scroll clipping refresh follows all child OnShow handlers")
                equal(frame:GetWidth(), width, "expansion does not depend on changing window width")
                equal(frame:GetHeight(), height, "expansion does not depend on changing window height")
            end
        end
        for _, group in ipairs(frame.Fields) do
            equal(select(2, group.Toggle.Icon:GetFont()) > select(2, group.TitleText:GetFont()), true,
                "expand symbols use a slightly larger font than the section title")
        end
        local refresh, calls = panel.Refresh, 0
        panel.Refresh = function(self)
            calls = calls + 1
            refresh(self)
        end
        local metrics = frame.Fields[2]
        metrics:SetCollapsed(true); metrics:SetCollapsed(false)
        metrics:SetCollapsed(true); metrics:SetCollapsed(false)
        t.tick(0)
        equal(calls, 1, "rapid section toggles share one final refresh")
        equal(rectVersion, shownVersion, "rapid toggles also refresh the final visible child bounds")
        panel.Refresh = refresh
        equal(frame:GetScript("OnUpdate"), nil, "section rendering does not use continuous polling")
    end
end
