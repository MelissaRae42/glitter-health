local addonName, Health = ...

local SAMPLE_INTERVAL = 0.20
local MAX_SAMPLE_GAP = 0.60
local AREA_DWELL_SECONDS = 1
local RUN_SPEED = 4
local JUMP_INTERVAL = 0.20

local active, initialized, inCombat
local adventure
local lastSample, lastJump
local sampledDay
local area, areaSince
local wasOnFoot, wasSwimming, wasExercising
local nextSample = 0

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function yes(value)
    return readable(value) and value == true
end

local function no(value)
    return readable(value) and not value
end

local function canTrack()
    return no(UnitIsDeadOrGhost("player")) and no(UnitOnTaxi("player"))
        and no(UnitInVehicle("player")) and no(IsFlying())
end

local function resetSample()
    lastSample, sampledDay = nil, nil
    area, areaSince = nil, nil
    wasOnFoot, wasSwimming, wasExercising = nil, nil, nil
end

local function outdoorArea()
    if not yes(IsOutdoors()) or not no(IsInInstance()) then return end
    local zone, subzone = GetRealZoneText(), GetSubZoneText()
    if not readable(zone) or type(zone) ~= "string" or zone == "" then return end
    if not readable(subzone) or type(subzone) ~= "string" or subzone == "" or subzone == zone then
        return zone
    end
    return zone .. "\031" .. subzone
end

local function trackExplore(day, now, eligible)
    local here = eligible and outdoorArea() or nil
    if here ~= area then
        area, areaSince = here, now
    end
    if here and areaSince and now - areaSince >= AREA_DWELL_SECONDS then
        areaSince = nil
        if not day.areas[here] then
            day.areas[here] = true
            day.explore = day.explore + 1
        end
        Health.RecordAdventureArea(here)
    end
end

local function sample(now)
    local day = Health.Today()
    local elapsed = sampledDay == day and lastSample and now - lastSample or 0
    if elapsed > MAX_SAMPLE_GAP or elapsed < 0 then
        resetSample()
        elapsed = 0
    end

    local eligible = canTrack()
    local unmounted = eligible and no(IsMounted())
    local speed = unmounted and GetUnitSpeed("player") or 0
    if not readable(speed) or type(speed) ~= "number" then speed = 0 end
    local moving = speed > 0.1
    local swimming = IsSwimming()
    local onFoot = unmounted and no(swimming) and moving and no(IsFalling())
    local swimmingMoving = unmounted and yes(swimming) and moving
    local exercising = unmounted and (inCombat or swimmingMoving or (onFoot and speed >= RUN_SPEED))

    if onFoot and wasOnFoot then
        local yards = speed * elapsed
        day.move = day.move + yards
        day.footYards = day.footYards + yards
        adventure.move = adventure.move + yards
        adventure.footYards = adventure.footYards + yards
    elseif swimmingMoving and wasSwimming then
        local yards = speed * elapsed
        day.move = day.move + yards
        adventure.move = adventure.move + yards
    end
    if exercising and wasExercising then
        day.exercise = day.exercise + elapsed
        adventure.exercise = adventure.exercise + elapsed
    end

    if sampledDay ~= day then area, areaSince = nil, nil end
    trackExplore(day, now, eligible)
    lastSample, sampledDay = now, day
    wasOnFoot, wasSwimming, wasExercising = onFoot, swimmingMoving, exercising
    Health.Refresh()
end

local function countJump()
    if not active or not canTrack() or not no(IsMounted()) or not no(IsSwimming()) or not no(IsFalling()) then return end
    local now = GetTime()
    if lastJump and now - lastJump < JUMP_INTERVAL then return end
    local day = Health.Today()
    lastJump = now
    day.jumps = day.jumps + 1
    adventure.jumps = adventure.jumps + 1
    Health.Refresh()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, name, reloading)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        local hudState = Health.Init()
        Health.jumpTracking = type(JumpOrAscendStart) == "function"
            and type(hooksecurefunc) == "function"
            and pcall(hooksecurefunc, "JumpOrAscendStart", countJump)
        Health.BuildUI(hudState)
        initialized = true
        self:UnregisterEvent("ADDON_LOADED")
        return
    end
    if not initialized then return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        inCombat = event == "PLAYER_REGEN_DISABLED"
        return
    end
    active = event == "PLAYER_ENTERING_WORLD"
    if active and not adventure then adventure = Health.BeginAdventure(reloading == true) end
    inCombat = active and yes(UnitAffectingCombat("player"))
    resetSample()
    lastJump = nil
    nextSample = 0
    if active then Health.Refresh() end
end)
events:SetScript("OnUpdate", function()
    if not active then return end
    local now = GetTime()
    if now < nextSample then return end
    nextSample = now + SAMPLE_INTERVAL
    sample(now)
end)
