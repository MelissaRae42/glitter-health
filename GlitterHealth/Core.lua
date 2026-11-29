local addonName, Health = ...

Health.title = "Glitter Health"
Health.yardsPerMile = 1760
local STEP_LENGTH_YARDS = 2.8
Health.badges = {
    { key = "firstSpark", stat = "bestDay", name = "First Spark", goal = 3, detail = "Close all three rings in one day." },
    { key = "scenicRoute", stat = "areas", name = "Scenic Route", goal = 25, detail = "Visit 25 distinct outdoor areas." },
    { key = "certifiedBouncer", stat = "jumps", name = "Certified Bouncer", goal = 1000, detail = "Record 1,000 jumps." },
    { key = "glitterTrail", stat = "miles", name = "Glitter Trail", goal = 10, unit = "mi", detail = "Travel 10 miles on foot or swimming." },
    { key = "happyFeet", stat = "steps", name = "Happy Feet", goal = 10000, detail = "Log 10,000 estimated steps." },
    { key = "steadySpark", stat = "minutes", name = "Steady Spark", goal = 60, unit = "min", detail = "Log 60 minutes of exercise." },
    { key = "magnificentSeven", stat = "tripleDays", name = "Magnificent Seven", goal = 7, detail = "Close all three rings on 7 different days." },
    { key = "bootsWereMade", stat = "miles", name = "These Boots Were Made", goal = 50, unit = "mi", detail = "Travel 50 miles on foot or swimming." },
    { key = "wanderlust", stat = "areas", name = "Wanderlust", goal = 100, detail = "Visit 100 distinct outdoor areas." },
    { key = "starlightStamina", stat = "minutes", name = "Starlight Stamina", goal = 300, unit = "min", detail = "Log 300 minutes of exercise." },
    { key = "skybound", stat = "jumps", name = "Skybound", goal = 5000, detail = "Record 5,000 jumps." },
    { key = "constellation", stat = "tripleDays", name = "Constellation", goal = 25, detail = "Close all three rings on 25 different days." },
}

local function miles(yards)
    return ("%.2f mi"):format(yards / Health.yardsPerMile)
end

local function minutes(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60))
end

local function areas(count)
    return ("%d"):format(count)
end

Health.metrics = {
    { key = "move", label = "Move", color = { 1, 0.32, 0.64 },
        default = 2, unit = "mi", multiplier = 1760, minimum = 0.1, maximum = 1000,
        format = miles, detail = "Distance traveled on foot or swimming." },
    { key = "exercise", label = "Exercise", color = { 0.35, 0.92, 0.75 },
        default = 20, unit = "min", multiplier = 60, minimum = 1, maximum = 1440,
        format = minutes, detail = "Time spent running, swimming, or in combat." },
    { key = "explore", label = "Explore", color = { 1, 0.78, 0.38 },
        default = 5, unit = "areas", multiplier = 1, minimum = 1, maximum = 500, whole = true,
        format = areas, detail = "Distinct named outdoor areas visited." },
}

local db
local currentKey
local currentDay
local history
local pastTotals = {}
local milestoneHistory

local function validGoal(metric, value)
    return type(value) == "number" and value >= metric.minimum and value <= metric.maximum
        and (not metric.whole or value == math.floor(value))
end

local function numberOrZero(value)
    if type(value) == "number" and value >= 0 and value < math.huge then
        return value
    end
    return 0
end

local function newDay()
    local goals = {}
    for _, metric in ipairs(Health.metrics) do
        goals[metric.key] = db.goals[metric.key]
    end
    return { move = 0, exercise = 0, explore = 0, footYards = 0, jumps = 0, areas = {}, goals = goals }
end

function Health.Init()
    db = type(GlitterHealthForeverDB) == "table" and GlitterHealthForeverDB or {}
    GlitterHealthForeverDB = db
    db.days = type(db.days) == "table" and db.days or {}
    db.goals = type(db.goals) == "table" and db.goals or {}
    db.hud = type(db.hud) == "table" and db.hud or {}
    db.badges = type(db.badges) == "table" and db.badges or {}
    for _, metric in ipairs(Health.metrics) do
        if not validGoal(metric, db.goals[metric.key]) then
            db.goals[metric.key] = metric.default
        end
    end
    currentKey, currentDay, history = nil, nil, nil
    pastTotals = {}
    milestoneHistory = nil
    return db.hud
end

function Health.Today()
    local key = date("%Y-%m-%d")
    if key ~= currentKey then
        local day = db.days[key]
        if type(day) == "table" then
            day.areas = type(day.areas) == "table" and day.areas or {}
            day.goals = type(day.goals) == "table" and day.goals or {}
            for _, metric in ipairs(Health.metrics) do
                day[metric.key] = numberOrZero(day[metric.key])
                day.goals[metric.key] = db.goals[metric.key]
            end
            day.footYards = numberOrZero(day.footYards)
            day.jumps = numberOrZero(day.jumps)
        else
            day = newDay()
            db.days[key] = day
        end
        currentKey, currentDay, history = key, day, nil
        pastTotals = {}
        milestoneHistory = nil
    end
    return currentDay
end

function Health.GetGoals()
    return db.goals
end

function Health.SetGoals(values)
    for _, metric in ipairs(Health.metrics) do
        if not validGoal(metric, values[metric.key]) then
            local whole = metric.whole and "whole number of " or ""
            return false, ("%s accepts a %s%g–%g %s."):format(
                metric.label, whole, metric.minimum, metric.maximum, metric.unit)
        end
    end
    local day = Health.Today()
    for _, metric in ipairs(Health.metrics) do
        local goal = values[metric.key]
        db.goals[metric.key], day.goals[metric.key] = goal, goal
    end
    return true
end

function Health.Progress(day, metric)
    local amount = day and numberOrZero(day[metric.key]) or 0
    local goal = day and type(day.goals) == "table" and day.goals[metric.key]
    if not validGoal(metric, goal) then
        goal = db.goals[metric.key]
    end
    return amount, goal, amount / (goal * metric.multiplier)
end

function Health.EstimatedSteps(day)
    return math.floor(numberOrZero(day.footYards) / STEP_LENGTH_YARDS)
end

function Health.BeginAdventure(reloading)
    if not reloading or type(db.adventure) ~= "table" then
        db.adventure = { move = 0, exercise = 0, jumps = 0, footYards = 0, areas = {}, visited = {} }
    end
    return db.adventure
end

function Health.Adventure()
    return db.adventure
end

local function countMilestoneArea(history, key)
    if not history.areas[key] then
        history.areas[key] = true
        history.explore = history.explore + 1
    end
end

function Health.RecordAdventureArea(key)
    local adventure = db.adventure
    if not adventure.visited[key] then
        adventure.visited[key] = true
        adventure.areas[#adventure.areas + 1] = key
    end
    if milestoneHistory then countMilestoneArea(milestoneHistory, key) end
end

function Health.AreaLabel(key)
    local zone, subzone = key:match("^([^\031]+)\031(.+)$")
    return subzone and subzone .. " · " .. zone or key
end

local function newTotals()
    return { move = 0, exercise = 0, explore = 0, steps = 0, jumps = 0, closed = 0 }
end

local function addDay(totals, day)
    local closed = 0
    for _, metric in ipairs(Health.metrics) do
        local amount, _, progress = Health.Progress(day, metric)
        totals[metric.key] = totals[metric.key] + amount
        if progress >= 1 then closed = closed + 1 end
    end
    totals.closed = totals.closed + closed
    totals.steps = totals.steps + Health.EstimatedSteps(day)
    totals.jumps = totals.jumps + numberOrZero(day.jumps)
    return closed
end

local function visitEarlierDays(period, visit)
    if period == "daily" then return end
    local startKey = ""
    if period == "weekly" then
        local now = date("*t")
        local monday = time({ year = now.year, month = now.month,
            day = now.day - (now.wday + 5) % 7, hour = 12 })
        startKey = date("%Y-%m-%d", monday)
    elseif period == "monthly" then
        startKey = currentKey:sub(1, 7) .. "-01"
    end
    for key, day in pairs(db.days) do
        if type(key) == "string" and key:match("^%d%d%d%d%-%d%d%-%d%d$")
            and key >= startKey and key < currentKey and type(day) == "table" then
            visit(key, day)
        end
    end
end

function Health.UpdateBadges(day, closed)
    if not milestoneHistory then
        milestoneHistory = { areas = {}, explore = 0, mostClosed = 0, tripleDays = 0,
            stats = newTotals(), progress = {} }
        local function visitAreas(record)
            if type(record.areas) ~= "table" then return end
            for key, visited in pairs(record.areas) do
                if type(key) == "string" and visited then countMilestoneArea(milestoneHistory, key) end
            end
        end
        visitAreas(day)
        visitEarlierDays("lifetime", function(_, record)
            local count = addDay(milestoneHistory.stats, record)
            milestoneHistory.mostClosed = math.max(count, milestoneHistory.mostClosed)
            if count == #Health.metrics then
                milestoneHistory.tripleDays = milestoneHistory.tripleDays + 1
            end
            visitAreas(record)
        end)
    end
    local progress, past = milestoneHistory.progress, milestoneHistory.stats
    progress.bestDay = math.max(closed, milestoneHistory.mostClosed)
    progress.areas = milestoneHistory.explore
    progress.jumps = past.jumps + numberOrZero(day.jumps)
    progress.miles = math.floor((past.move + numberOrZero(day.move)) / Health.yardsPerMile)
    progress.minutes = math.floor((past.exercise + numberOrZero(day.exercise)) / 60)
    progress.steps = past.steps + Health.EstimatedSteps(day)
    progress.tripleDays = milestoneHistory.tripleDays + (closed == #Health.metrics and 1 or 0)
    for _, badge in ipairs(Health.badges) do
        if not db.badges[badge.key] and progress[badge.stat] >= badge.goal then db.badges[badge.key] = true end
    end
end

function Health.BadgeProgress(badge)
    local earned = db.badges[badge.key] == true
    local progress = milestoneHistory and milestoneHistory.progress[badge.stat] or 0
    return earned and badge.goal or math.min(progress, badge.goal), earned
end

function Health.WellbeingTotals(period)
    local today = Health.Today()
    local totals = newTotals()
    if period ~= "daily" then
        local past = pastTotals[period]
        if not past then
            past = newTotals()
            visitEarlierDays(period, function(_, day) addDay(past, day) end)
            pastTotals[period] = past
        end
        for key, amount in pairs(past) do totals[key] = amount end
    end
    addDay(totals, today)
    return totals
end

function Health.ExportCSV(period)
    local today = Health.Today()
    local dates = {}
    visitEarlierDays(period, function(key) dates[#dates + 1] = key end)
    table.sort(dates)
    dates[#dates + 1] = currentKey

    local lines = { "date,distance_miles,exercise_seconds,area_visits,estimated_steps,jumps,goals_closed" }
    for _, key in ipairs(dates) do
        local day = key == currentKey and today or db.days[key]
        local stats = newTotals()
        addDay(stats, day)
        lines[#lines + 1] = ("%s,%.6f,%.3f,%d,%d,%d,%d"):format(key, stats.move / Health.yardsPerMile,
            stats.exercise, stats.explore, stats.steps, stats.jumps, stats.closed)
    end
    return table.concat(lines, "\n") .. "\n", #dates
end

function Health.History()
    Health.Today()
    if history then return history end
    local now = date("*t")
    history = {}
    for offset = 6, 0, -1 do
        -- Use local noon so a daylight-saving transition cannot repeat or skip a date.
        local stamp = time({ year = now.year, month = now.month, day = now.day - offset, hour = 12 })
        local key = date("%Y-%m-%d", stamp)
        history[#history + 1] = { label = offset == 0 and "Today" or date("%a %d", stamp), day = db.days[key] }
    end
    return history
end
