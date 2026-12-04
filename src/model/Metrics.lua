local Metrics = {}
PerHour.Metrics = Metrics

function Metrics:IsAtMaxLevel(level, maximum)
    maximum = maximum or (GetMaxPlayerLevel and GetMaxPlayerLevel())
    return Utils:IsFiniteNumber(level) and Utils:IsFiniteNumber(maximum)
        and maximum > 0 and level >= maximum
end

-- Historical views use the session's start context, never the player's live level.
function Metrics:HasExperience(record)
    if type(record.startAtMaxLevel) == "boolean" then return not record.startAtMaxLevel end
    return not self:IsAtMaxLevel(record.startLevel)
end

function Metrics:GetSummaryOrder(...)
    local includeExperience = false
    for _, record in ipairs({...}) do includeExperience = includeExperience or self:HasExperience(record) end
    local order = {}
    for _, name in ipairs(PerHour.MetricOrder) do
        -- Reputation is expanded into its individual factions in consultation views.
        if name ~= "Reputation" and (name ~= "Experience" or includeExperience) then order[#order+1] = name end
    end
    return order
end

function Metrics:GetPositionLabel(index, count)
    if index == 1 then return "Primary" end
    if index == 2 then return "Secondary" end
    if count == 3 then return "Tertiary" end
    if count == 4 then return index == 3 and "Tertiary upper" or "Tertiary lower" end
    return "Tertiary "..(index-2)
end

function Metrics:GetState()
    local settings = PerHour.Stores.Settings
    local level, maximum = UnitLevel("player"), GetMaxPlayerLevel and GetMaxPlayerLevel()
    local state = {level=level, maximum=maximum, capped=self:IsAtMaxLevel(level, maximum),
        enabled={}, order={}, visible={}, positions={}, mode=settings:Get("panelType")}
    for _, name in ipairs(PerHour.MetricOrder) do
        state.enabled[name] = name ~= "Experience" or not state.capped
    end
    for _, name in ipairs(settings:GetOrder()) do
        if state.enabled[name] then state.order[#state.order+1] = name end
    end
    local limit = state.mode == "focused" and 1 or state.mode == "extended" and 2 or #state.order
    for index, name in ipairs(state.order) do
        state.positions[index] = {metric=name, label=self:GetPositionLabel(index, #state.order)}
        if index <= limit then state.visible[#state.visible+1] = name end
    end
    return state
end

-- A missing reading does not remove a metric or shift any configured position.
function Metrics:GetReading(name)
    local module = PerHour.Modules[name]
    if name == "Reputation" and not module:HasTrackedFaction() then
        return {total=0, duration=0, available=false}
    end
    if not PerHour.Session.Current then return {total=0, duration=0, available=true} end
    local state = module.State
    return {total=state.Element, duration=state.Time, available=state.HasStarted and state.Available ~= false,
        partial=state.Partial, issue=state.Issue, pending=name == "Gold" and next(state.PendingPrices) ~= nil}
end

function Metrics:RefreshViews(forceSettings)
    local state = self:GetState()
    local key = state.mode..":"..table.concat(state.order, ",")
    local changed = key ~= self.PresentationKey
    self.PresentationKey = key
    local settings = PerHour.SettingsPanel
    if (changed or forceSettings) and settings.Frame and settings.Frame:IsShown() then settings:Refresh(state) end
    PerHour.Dashboard:RefreshDisplays(state)
end

function Metrics:RequestRefresh(forceSettings)
    self.RefreshSettings = self.RefreshSettings or forceSettings
    if self.RefreshScheduled then return end
    self.RefreshScheduled = true
    C_Timer.After(0, function()
        local refreshSettings = self.RefreshSettings
        self.RefreshScheduled, self.RefreshSettings = false, false
        self:RefreshViews(refreshSettings)
    end)
end

function Metrics:Init()
    local frame = CreateFrame("Frame")
    self.Frame = frame
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "UPDATE_FACTION"}) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_XP_UPDATE" and ((issecretvalue and issecretvalue(unit)) or unit ~= "player") then return end
        self:RequestRefresh(true)
    end)
end
