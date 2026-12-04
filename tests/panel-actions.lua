return function(t,fresh)
    fresh()
    local equal=t.equal
    local panels,dashboard=PerHour.SessionPanels,PerHour.Dashboard
    PerHour.SettingsPanel:Show(); panels:ShowHistory()
    PerHour.Session:Start(); panels:ShowCurrent()
    for _,button in ipairs({PerHour.SettingsPanel.Frame.Actions.close,panels.History.Actions.compare}) do
        equal(button:GetWidth(),96,"normal footer actions use the same minimum width")
        equal(button:GetHeight(),28,"normal footer actions use the same height")
    end
    local actions=dashboard.Frame.Actions
    equal(actions.history.Icon.texture,"Interface\\Icons\\INV_Scroll_03","History preserves the old Sessions icon")
    equal(actions.current.Icon.texture,"Interface\\Icons\\INV_Misc_Note_06","Current Session shares the history row icon")
    equal(actions.finish.Icon.texture,"Interface\\Icons\\Inv_enchant_formulagood_01","Finish uses the chosen formula icon")
    equal(actions.discard.Icon.texture,"Interface\\Icons\\Inv_misc_bandage_07","Discard uses the chosen bandage icon")
    equal(actions.sessions,nil,"the tracker no longer has a Sessions dropdown")
    equal(actions.settings,nil,"Settings no longer occupies the tracker footer")
    equal(actions.primary:GetWidth(),96,"normal button defaults preserve the fixed session action width")
    local previous
    for _,key in ipairs({"history","current","primary","discard","finish"}) do
        local button=actions[key]
        local offset=select(4,button:GetPoint())
        if previous then equal(offset > previous,true,"the five controls retain their requested order") end
        previous=offset
        equal(button:IsShown(),true,"session controls keep stable visible positions")
    end
    equal(select(4,actions.primary:GetPoint())+actions.primary:GetWidth()/2,dashboard.Frame.ActionBar:GetWidth()/2,
        "the primary control stays centered between two icons on each side")
    equal(panels.Details.Actions.announce.Icon.texture,"Interface\\Icons\\INV_Scroll_03","Details Announce inherits the shared menu icon")
    panels.Details.ActionBar.scripts.OnSizeChanged(panels.Details.ActionBar,900)
    equal(panels.Details.SessionFrames[1].Body.Rename:GetWidth(),72,"inline Rename uses the shared enlarged width")
    equal(panels.Details.SessionFrames[1].Body.Rename:GetHeight(),24,"inline Rename uses the shared enlarged height")
    equal(panels.Details.Actions.rename,nil,"Details does not duplicate Rename in the footer")
    panels.History:Hide(); actions.history:Click()
    equal(panels.History:IsShown(),true,"History opens directly from the tracker")
    panels.Details:Hide(); actions.current:Click()
    equal(panels.Details:IsShown(),true,"Current Session opens the existing Details window directly")
    equal(panels.CurrentDetails,true,"Current Session targets the live session")
    actions.finish:Click()
    equal(panels.FinishDialog:IsShown(),true,"Finish opens the shared confirmation directly")
    equal(PerHour.Session.Current ~= nil,true,"the direct Finish button still requires confirmation")
    panels.FinishDialog.Actions.cancel:Click()
    panels.Details.Actions.finish:Click()
    equal(panels.FinishDialog:IsShown(),true,"the retained footer button reopens the same confirmation")
    panels.FinishDialog.Actions.cancel:Click()
    t.finish(); t.tick(0); panels:RefreshHistory()
    for _,key in ipairs({"current","finish","discard"}) do
        equal(actions[key].enabled,false,"current-session actions are disabled after Finish")
        equal(actions[key]:IsShown(),true,"disabled actions keep their layout slots")
    end
    local row
    panels.History.ScrollBox:ForEachFrame(function(frame) if frame.Data.kind == "history" then row=frame.Body end end)
    equal(row.Rename:GetWidth(),72,"list Rename has more horizontal padding between its neighboring icons")
    equal(row.Rename:GetHeight(),24,"list Rename matches the Delete icon height")
    equal(row.Open.Icon.texture,"Interface\\Icons\\INV_Misc_Note_06","session view action remains distinct from a menu")

    local clicked=0
    local panel=PerHour.Components:CreatePanel(UIParent,{name="TestActionDefaults",title="Actions",width=700,height=180,
        actions={{key="long",text="Delete Session"},{key="menu",texture="old-icon",menu=function(_,root)
            root:CreateButton("Action",function() clicked=clicked+1 end)
        end}}})
    equal(panel.Actions.long:GetWidth() >= panel.Actions.long:GetFontString():GetStringWidth()+32,true,
        "long normal labels reserve enough horizontal padding")
    equal(panel.Actions.menu.kind,"DropdownButton","menu actions automatically create a native dropdown")
    equal(panel.Actions.menu.Icon.texture,"Interface\\Icons\\INV_Scroll_03","menu role consistently selects the standard icon")
    panel:Show(); panel.Actions.menu:SetMenuOpen(true)
    panel.Actions.menu.menuDescription.items[1].callback()
    equal(clicked,1,"standard menu icon preserves action routing")
    panel:Hide()
    equal(panel.Actions.menu:IsMenuOpen(),false,"hiding its panel still closes the dropdown")
end
