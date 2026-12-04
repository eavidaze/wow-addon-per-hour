local Components, Settings = PerHour.Components, PerHour.Stores.Settings
local Panel = {}
local POSITION_LABELS = {"Primary","Secondary","Tertiary upper","Tertiary lower"}
PerHour.SettingsPanel = Panel
function Panel:RefreshReputation(rebuild)
    if not self.ReputationField or self.ReadingFactions then return end
    self.ReadingFactions = true
    if rebuild then self.ReputationOptions = PerHour.Modules.Reputation:GetTrackableFactions() end
    local data = C_Reputation.GetWatchedFactionData()
    local id = data and data.factionID or 0
    local found = false
    for _, option in ipairs(self.ReputationOptions) do if option.value == id then found = true end end
    if not found and data then self.ReputationOptions[#self.ReputationOptions+1] = {value=id,label=data.name} end
    self.ReputationField:SetOptions(self.ReputationOptions,id)
    self.ReadingFactions = false
end
function Panel:Apply()
    self:Refresh()
    PerHour.Dashboard:RefreshDisplays()
end
function Panel:RequestRefresh()
    if self.RefreshScheduled then return end
    self.RefreshScheduled = true
    C_Timer.After(0, function()
        self.RefreshScheduled = false
        if self.Frame:IsVisible() then self:Refresh() end
    end)
end
function Panel:CreateSection(title, collapsed)
    return Components:CreateFormGroup(self.Frame.FormContent, {
        title=title, collapsible=true, collapsed=collapsed,
        onCollapsedChanged=function() self:RequestRefresh() end,
    })
end
function Panel:Swap(firstName, secondName)
    local first,second
    for index,name in ipairs(Settings:GetOrder()) do
        if name == firstName then first=index end
        if name == secondName then second=index end
    end
    if first and second then Settings:Swap(first,second); self:Apply() end
end
function Panel:Refresh()
    if not self.Frame or self.Refreshing then return end
    self.Refreshing = true
    self.PanelType:SetValue(Settings:Get("panelType"),true)
    self.Rate:SetValue(Settings:GetRate(),true)
    self.Duration:SetValue(Settings:Get("showDuration"),true)
    self.ExperienceEstimates:SetValue(Settings:GetEstimatesEnabled("Experience"),true)
    self.ReputationEstimates:SetValue(Settings:GetEstimatesEnabled("Reputation"),true)
    self.VendorPricesOnly:SetValue(Settings:GetVendorPricesOnly(),true)
    self.Gauge:SetValue(Settings:GetSpeedometerEnabled(),true)
    self.Scale:SetValue(Settings:GetSpeedometerLevel(),true)
    self.Scale:SetShown(Settings:GetSpeedometerEnabled())
    local order,capped = PerHour.Dashboard:GetConfiguredOrder()
    self.ExperienceGroup:SetShown(not capped)
    local options = {}
    for _, name in ipairs(order) do options[#options+1] = {value=name,label=name} end
    for index,field in ipairs(self.Positions) do
        field:SetShown(order[index] ~= nil)
        if order[index] then
            field.Label:SetText(index == 3 and capped and "Tertiary"
                or POSITION_LABELS[index])
            field.Metric=order[index]; field:SetOptions(options,order[index])
        end
    end
    self:RefreshReputation()
    -- Hidden children do not fire OnShow/OnHide when their visibility changes.
    -- Finish every group's geometry before the panel's first visible layout.
    for _,group in ipairs(self.Frame.Fields) do group:LayoutFields() end
    self.Frame:LayoutFields()
    self.Refreshing = false
end
function Panel:Show()
    if not self.Frame then
        local frame = Components:CreatePanel(UIParent,{
            name="PerHourSettingsPanel",title="Per Hour Settings",titleBox=true,width=560,height=600,
            form=true,scrollable=true,contentSpacing=12,draggable=true,
            actions={{key="close",text="Close",onClick=function(panel) panel:Hide() end}},
        })
        self.Frame = frame
        frame:SetFrameStrata("DIALOG")
        frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
        if UISpecialFrames then table.insert(UISpecialFrames,"PerHourSettingsPanel") end
        local general = self:CreateSection("General")
        self.PanelType = general:AddField({type="select",label="Layout",value=Settings:Get("panelType"),
            options={{value="focused",label="Focused"},{value="extended",label="Extended"},{value="full",label="Full"}},
            onChanged=function(value) Settings:Set("panelType",value); self:Apply() end})
        self.Rate = general:AddField({type="select",label="Rate",value=Settings:GetRate(),
            options={{value="hour",label="Per hour"},{value="minute",label="Per minute"}},
            onChanged=function(value) Settings:SetRate(value); self:Apply() end})
        frame:AddField(general)
        local metrics = self:CreateSection("Metrics Order")
        self.Positions = {}
        for index,label in ipairs(POSITION_LABELS) do
            local field
            field = metrics:AddField({type="select",label=label,value=Settings:GetOrder()[index],
                options={{value="Experience",label="Experience"},{value="Gold",label="Gold"},
                    {value="Honor",label="Honor"},{value="Reputation",label="Reputation"}},
                onChanged=function(value) self:Swap(field.Metric,value) end})
            self.Positions[index] = field
        end
        self.Duration = metrics:AddField({type="checkbox",label="Show duration",value=Settings:Get("showDuration"),
            tooltip="Show the session's active time on the Full and Extended dashboards. Paused time is excluded. Focused always hides duration; hiding it does not stop tracking.",
            onChanged=function(value) Settings:Set("showDuration",value); self:Apply() end})
        frame:AddField(metrics)
        local experience = self:CreateSection("Experience", true)
        self.ExperienceGroup=experience
        local gauge = experience:AddField({type="group",label="Show speedometer",fields={
            {type="checkbox",label="Show speedometer",value=Settings:GetSpeedometerEnabled(),
                onChanged=function(value) Settings:SetSpeedometerEnabled(value); self:Apply() end},
            {type="slider",fill=true,min=1,max=10,step=1,value=Settings:GetSpeedometerLevel(),
                format=function(value) return PerHour.Format:Compact(PerHour.SpeedometerScales:GetMaximum(value,Settings:GetRate()))
                    .. (Settings:GetRate() == "minute" and "/m" or "/h") end,
                onChanged=function(value) Settings:SetSpeedometerLevel(value); self:Apply() end},
        }})
        self.Gauge,self.Scale = gauge.Fields[1],gauge.Fields[2]
        self.ExperienceEstimates = experience:AddField({type="checkbox",label="Show estimates",
            value=Settings:GetEstimatesEnabled("Experience"),
            onChanged=function(value) Settings:SetEstimatesEnabled("Experience",value); self:Apply() end})
        frame:AddField(experience)
        local gold = self:CreateSection("Gold", true)
        self.VendorPricesOnly = gold:AddField({type="checkbox",label="Use vendor prices only",
            tooltip="Use vendor sell prices for new item records, ignoring TSM and Auctionator. Recorded prices stay unchanged.",
            value=Settings:GetVendorPricesOnly(),
            onChanged=function(value) Settings:SetVendorPricesOnly(value); self:Apply() end})
        frame:AddField(gold)
        local reputation = self:CreateSection("Reputation", true)
        self.ReputationOptions = {{value=0,label="None"}}
        self.ReputationField = reputation:AddField({type="select",label="Tracked faction",value=0,
            options=self.ReputationOptions,maxMenuHeight=300,onChanged=function(value)
                if value == 0 then C_Reputation.SetWatchedFactionByIndex(0) else C_Reputation.SetWatchedFactionByID(value) end
                self:RefreshReputation(); PerHour.Dashboard:RequestRefresh()
            end})
        self.ReputationEstimates = reputation:AddField({type="checkbox",label="Show estimates",
            value=Settings:GetEstimatesEnabled("Reputation"),
            onChanged=function(value) Settings:SetEstimatesEnabled("Reputation",value); self:Apply() end})
        frame:AddField(reputation)
        frame:RegisterEvent("UPDATE_FACTION")
        frame:RegisterEvent("PLAYER_LEVEL_UP")
        frame:SetScript("OnEvent",function(_, event)
            if not frame:IsShown() then return end
            if event == "UPDATE_FACTION" then self:RefreshReputation()
            else self:RequestRefresh() end
        end)
        frame:HookScript("OnShow",function()
            -- Native dropdowns also initialize on show. Refresh once after their
            -- handlers, with final visible dimensions, rather than waiting for a drag.
            self:RequestRefresh()
        end)
    end
    self:RefreshReputation(true)
    self:Refresh()
    self.Frame:Show(); self.Frame:Raise()
end
