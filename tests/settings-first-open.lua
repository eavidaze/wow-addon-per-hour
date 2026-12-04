return function(t,fresh)
    fresh()
    local equal=t.equal
    t.progress({level=60,xp=0,maximum=0})
    t.event("PLAYER_XP_UPDATE","player"); t.tick(0)
    local components,panel=PerHour.Components,PerHour.SettingsPanel
    local createPanel=components.CreatePanel
    local visibleGenerations={}
    components.CreatePanel=function(self,parent,settings)
        local frame=createPanel(self,parent,settings)
        if settings.name == "PerHourSettingsPanel" then
            frame:HookScript("OnShow",function()
                -- This runs before the descendants' OnShow handlers. The hidden
                -- fourth metric must already be removed from the group's geometry.
                equal(frame.Fields[2]:GetHeight(),192,"first Show starts with the final max-level metric layout")
                for index,field in ipairs(panel.Positions) do
                    local generate=field.Control.GenerateMenu
                    field.Control.GenerateMenu=function(control,...)
                        if control:IsVisible() then visibleGenerations[index]=(visibleGenerations[index] or 0)+1 end
                        return generate(control,...)
                    end
                end
            end)
        end
        return frame
    end
    panel:Show()
    components.CreatePanel=createPanel
    t.tick(0)
    for index=1,3 do
        local field=panel.Positions[index]
        equal(field:IsVisible(),true,"configured metric rows are visible on the first open")
        equal((visibleGenerations[index] or 0) > 0,true,"first-open dropdown selections refresh after native Show")
        equal(field.Control:GetText(),({"Gold","Honor","Reputation"})[index],"first-open selectors show the configured metric")
    end
    equal(panel.Positions[4]:IsShown(),false,"the unavailable fourth slot stays hidden at maximum level")
    local height=panel.Frame:GetHeight()
    panel.Frame:Hide(); panel:Show(); t.tick(0)
    equal(panel.Frame:GetHeight(),height,"reopening does not need to repair the first-open dimensions")
    equal(panel.Frame:GetScript("OnUpdate"),nil,"Settings uses no continuous layout polling")
end
