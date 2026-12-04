return function(t,fresh)
    fresh()
    local equal=t.equal
    local dashboard,settings=PerHour.Dashboard,PerHour.Stores.Settings
    local frame=dashboard.Frame
    local button,close=frame.PanelTypeButton,frame.CloseButton
    equal(button:GetWidth(),close:GetWidth(),"layout and close controls use the same native width")
    equal(button:GetHeight(),close:GetHeight(),"layout and close controls use the same native height")
    equal(button:GetFrameLevel(),close:GetFrameLevel(),"both corner controls render above the panel border")
    equal(button:GetHighlightTexture().atlas,close:GetHighlightTexture().atlas,"both corners share the native RedButton highlight")
    equal(button:GetNormalTexture().atlas,"RedButton-Condense","Full uses Forever's matching condense artwork")
    local hovered
    for _,region in ipairs({frame,button,close}) do
        region.IsMouseOver=function(self) return self:IsVisible() and hovered == self end
    end
    frame:GetScript("OnLeave")(frame)
    equal(button:IsShown(),false,"panel-type button starts hidden away from the tracker")
    equal(close:IsShown(),false,"X shares the panel-type button's hidden state")
    hovered=frame
    dashboard.Displays[1]:GetScript("OnEnter")(dashboard.Displays[1])
    equal(button:IsShown() and close:IsShown(),true,"hovering a readout reveals both corners")
    hovered=button
    frame:GetScript("OnLeave")(frame)
    equal(button:IsShown() and close:IsShown(),true,"the protruding left button keeps both corners visible")
    button:GetScript("OnEnter")(button)
    equal(GameTooltip:GetText(),"Layout: Full","tooltip identifies the initial layout")
    local height=frame:GetHeight()
    local buttonLeft,buttonTop=button:GetLeft(),button:GetTop()
    for _,step in ipairs({{"focused","Focused","Extended",1},{"extended","Extended","Full",2},{"full","Full","Focused",4}}) do
        button:Click()
        equal(settings:Get("panelType"),step[1],"corner click selects "..step[2])
        local atlas=step[1] == "full" and "RedButton-Condense" or "RedButton-Expand"
        equal(button:GetNormalTexture().atlas,atlas,"layout changes retain the native RedButton artwork")
        equal(button:GetPushedTexture().atlas,atlas.."-Pressed","pressed artwork matches the selected arrow")
        equal(PerHourRevampSettings.panelType,step[1],"corner selection is saved for the character")
        equal(GameTooltip:GetText(),"Layout: "..step[2],"tooltip refreshes without moving the mouse")
        equal(GameTooltip.singleLines[1],"Click to switch to "..step[3]..".","tooltip names the next mode")
        equal(frame:GetHeight(),height,"cycling preserves composition height")
        t.near(button:GetLeft(),buttonLeft,"cycling keeps the layout button's horizontal position")
        t.near(button:GetTop(),buttonTop,"cycling keeps the layout button's vertical position")
        for index,display in ipairs(dashboard.Displays) do
            equal(display:IsShown(),index <= step[4],"cycling updates visible readout "..index)
        end
        equal(PerHour.Session.Current,nil,"changing layout before Start leaves the session idle")
    end

    PerHour.SettingsPanel:Show()
    equal(PerHour.SettingsPanel.PanelType.Label:GetText(),"Layout","Settings uses the same Layout label as the tooltip")
    PerHour.Session:Start(); t.tick(5); t.honor(12)
    local current=PerHour.Session.Current
    button:Click()
    equal(PerHour.SettingsPanel.PanelType:GetValue(),"focused","corner selection updates an open Settings selector")
    equal(PerHour.Session.Current,current,"changing layout preserves the current session")
    equal(current.paused,false,"changing layout leaves running capture running")
    equal(current.duration,5,"changing layout preserves elapsed session time")
    equal(PerHour.Modules.Honor.State.Element,12,"changing layout preserves measured totals")
    PerHour.SettingsPanel.PanelType:SetValue("extended")
    equal(GameTooltip:GetText(),"Layout: Extended","Settings changes also refresh the corner tooltip")
    PerHour.Session:Pause(); button:Click()
    equal(current.paused,true,"changing layout leaves paused capture paused")

    hovered=close
    button:GetScript("OnLeave")(button)
    equal(GameTooltip:IsShown(),false,"leaving the panel-type button dismisses its tooltip")
    equal(button:IsShown() and close:IsShown(),true,"the protruding X keeps both corners visible")
    hovered=nil
    close:GetScript("OnLeave")(close)
    equal(button:IsShown() or close:IsShown(),false,"leaving the tracker hides both corners")
    hovered=frame; frame:GetScript("OnEnter")(frame)
    frame:Hide()
    equal(button:IsShown() or close:IsShown(),false,"hiding the tracker clears both corner buttons")
    hovered=nil; dashboard:Show()
    equal(button:IsShown() or close:IsShown(),false,"showing the tracker away from the cursor keeps corners hidden")
    equal(frame.Background:IsMouseClickEnabled(),false,"hover wiring keeps the background passive for dragging")

    button:Click()
    PerHour.Session:Save()
    t.reload(t.copy(PerHourRevampSession),0)
    equal(PerHour.Stores.Settings:Get("panelType"),"focused","corner selection survives a simulated client reload")
    PerHour.SettingsPanel:Show()
    equal(PerHour.SettingsPanel.PanelType:GetValue(),"focused","reopened Settings reflects the persisted corner selection")

    -- Native dragging can finish with left, center or right anchors. Preserve the
    -- actual position while changing the live anchor, so repeated clicks stay put.
    for _,placement in ipairs({
        {point="TOPLEFT",relativePoint="TOPLEFT",x=100,y=-200},
        {point="CENTER",relativePoint="CENTER",x=0,y=0},
        {point="TOPRIGHT",relativePoint="TOPRIGHT",x=-100,y=-200},
    }) do
        fresh()
        dashboard=PerHour.Dashboard; frame=dashboard.Frame; button=frame.PanelTypeButton
        frame:ClearAllPoints()
        frame:SetPoint(placement.point,UIParent,placement.relativePoint,placement.x,placement.y)
        local left,top=button:GetLeft(),button:GetTop()
        frame:GetScript("OnDragStop")(frame)
        t.near(button:GetLeft(),left,"finishing a drag preserves horizontal position from "..placement.point)
        t.near(button:GetTop(),top,"finishing a drag preserves vertical position from "..placement.point)
        local fullWidth=frame:GetWidth()
        for _=1,2 do
            for _,layout in ipairs({"focused","extended","full"}) do
                button:Click()
                equal(PerHour.Stores.Settings:Get("panelType"),layout,"consecutive corner clicks continue cycling after a drag")
                t.near(button:GetLeft(),left,"layout button stays horizontally fixed after "..placement.point.." drag")
                t.near(button:GetTop(),top,"layout button stays vertically fixed after "..placement.point.." drag")
                equal(frame:GetWidth() <= fullWidth,true,"layout changes only retract or extend the right edge")
            end
        end
        PerHour.SettingsPanel:Show()
        PerHour.SettingsPanel.PanelType:SetValue("focused")
        t.near(button:GetLeft(),left,"Settings layout changes preserve the same horizontal anchor")
        t.near(button:GetTop(),top,"Settings layout changes preserve the same vertical anchor")
        PerHour.Session:Save()
        t.reload(t.copy(PerHourRevampSession),0)
        button=PerHour.Dashboard.Frame.PanelTypeButton
        t.near(button:GetLeft(),left,"reload restores the fixed layout-button horizontal position")
        t.near(button:GetTop(),top,"reload restores the fixed layout-button vertical position")
        button:Click()
        t.near(button:GetLeft(),left,"first layout change after reload preserves the button position")
    end
end
