-- Extreme Angler: fishing guide logic. No WoW API calls here, so it can be
-- unit-tested outside the game (.tools/test.js).
local ADDON, ns = ...
local Logic = {}
ns.Logic = Logic

local BUCKET = 25
local MAX_ITEMS = 15
local CLEAN_SAMPLES = 10   -- casts in a bucket before "no escapes" counts
local FEW_SAMPLES = 20     -- total casts below this are marked "few samples"
local GREEN_RANGE = 75     -- above clean + this a zone is "too easy"

-- The zone a map belongs to: walks up from sub-maps (caves, buildings),
-- never returns a continent or world map. getInfo = C_Map.GetMapInfo.
local ZONE = 3
function Logic.ZoneOf(mapID, getInfo)
    local info = mapID and getInfo(mapID)
    while info and info.mapType and info.mapType > ZONE do
        mapID = info.parentMapID
        info = mapID and mapID > 0 and getInfo(mapID) or nil
    end
    if info and info.mapType == ZONE then return mapID end
    return nil
end

function Logic.Bucket(skill)
    return math.floor(skill / BUCKET) * BUCKET
end

local FIELD = { cast = "c", catch = "k", escape = "e" }

-- learn[mapID][bucket] = { c = casts, k = catches, e = escapes }
function Logic.Record(learn, mapID, effSkill, kind)
    local field = FIELD[kind]
    if not field then return end
    local zone = learn[mapID]
    if not zone then
        zone = {}
        learn[mapID] = zone
    end
    local b = Logic.Bucket(effSkill)
    local cell = zone[b]
    if not cell then
        cell = { c = 0, k = 0, e = 0 }
        zone[b] = cell
    end
    cell[field] = cell[field] + 1
end

-- learn[mapID].items[itemID] = count; junk (quality 0) is skipped,
-- the least caught items are dropped beyond MAX_ITEMS
function Logic.RecordItem(learn, mapID, itemID, qty, quality)
    if quality == 0 then return end
    local zone = learn[mapID]
    if not zone then
        zone = {}
        learn[mapID] = zone
    end
    local items = zone.items
    if not items then
        items = {}
        zone.items = items
    end
    items[itemID] = (items[itemID] or 0) + (qty or 1)
    local count = 0
    for _ in pairs(items) do count = count + 1 end
    while count > MAX_ITEMS do
        local minId, minCount
        for id, c in pairs(items) do
            if id ~= itemID and (not minCount or c < minCount) then minId, minCount = id, c end
        end
        items[minId] = nil
        count = count - 1
    end
end

-- Summary of a zone's learned data, or nil when nothing was recorded.
-- observedMin / observedClean say "it worked at this skill", not a threshold.
function Logic.Learned(zone)
    if not zone then return nil end
    local casts, catches, escapes = 0, 0, 0
    local observedMin, observedClean
    for b, cell in pairs(zone) do
        if type(b) == "number" then
            casts, catches, escapes = casts + cell.c, catches + cell.k, escapes + cell.e
            if cell.k > 0 and (not observedMin or b < observedMin) then observedMin = b end
            if cell.c >= CLEAN_SAMPLES and cell.e == 0 and (not observedClean or b < observedClean) then
                observedClean = b
            end
        end
    end
    if casts == 0 then return nil end
    return {
        casts = casts, catches = catches, escapes = escapes,
        observedMin = observedMin, observedClean = observedClean,
        fewSamples = casts < FEW_SAMPLES,
    }
end

-- "red" skill too low, "yellow" fish can escape, "green" good, "gray" too easy
function Logic.Classify(E, min, clean)
    if not (E and min and clean) then return nil end
    if E < min then return "red" end
    if E < clean then return "yellow" end
    if E < clean + GREEN_RANGE then return "green" end
    return "gray"
end

function Logic.BestBonus(ids, bonuses)
    local best = 0
    for _, id in ipairs(ids) do
        local b = bonuses[id]
        if b and b > best then best = b end
    end
    return best
end

local function SortKey(row)
    if row.min then return row.min end
    return row.learned and row.learned.observedMin
end

local function ByKey(a, b)
    local ka, kb = SortKey(a), SortKey(b)
    if ka and kb then
        if ka ~= kb then return ka < kb end
    elseif ka or kb then
        return ka ~= nil
    end
    return a.mapID < b.mapID
end

-- One row per zone from static data, the known new zones and learned data
function Logic.ZoneList(zones, newZones, learn)
    local rows, seen = {}, {}
    local function Add(mapID)
        if seen[mapID] then return end
        seen[mapID] = true
        local z = zones[mapID]
        rows[#rows + 1] = {
            mapID = mapID,
            min = z and z.min, clean = z and z.clean, src = z and z.src,
            learned = Logic.Learned(learn[mapID]),
        }
    end
    for mapID in pairs(zones) do Add(mapID) end
    for _, mapID in ipairs(newZones) do Add(mapID) end
    for mapID in pairs(learn) do Add(mapID) end
    table.sort(rows, ByKey)
    return rows
end

-- The hardest zones that are still "green" for skill E
function Logic.BestForYou(rows, E, n)
    local list = {}
    for _, row in ipairs(rows) do
        if Logic.Classify(E, row.min, row.clean) == "green" then list[#list + 1] = row end
    end
    table.sort(list, function(a, b)
        if a.clean ~= b.clean then return a.clean > b.clean end
        return a.mapID < b.mapID
    end)
    for i = n + 1, #list do list[i] = nil end
    return list
end

-- itemID -> list of mapIDs where it is caught
function Logic.FishIndex(zones, learn)
    local index, seen = {}, {}
    local function Add(itemID, mapID)
        local key = itemID .. ":" .. mapID
        if seen[key] then return end
        seen[key] = true
        local list = index[itemID]
        if not list then
            list = {}
            index[itemID] = list
        end
        list[#list + 1] = mapID
    end
    for mapID, z in pairs(zones) do
        for _, itemID in ipairs(z.fish or {}) do Add(itemID, mapID) end
    end
    for mapID, z in pairs(learn) do
        for itemID in pairs(z.items or {}) do Add(itemID, mapID) end
    end
    for _, list in pairs(index) do table.sort(list) end
    return index
end
