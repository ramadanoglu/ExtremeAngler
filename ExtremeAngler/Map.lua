-- Extreme Angler: fishing skill line on the world map.
-- Zone map: the zone's range and your skill. Continent map: the zone under the
-- cursor. Built on the first map open; does nothing while the map is closed.
local ADDON, ns = ...
local Map = {}
ns.Map = Map

local ZONE_TYPE = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
local CONTINENT_TYPE = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
local THROTTLE = 0.1

local holder, label, E
local elapsed, hovered = 0, nil

local function Hex(c)
    return ("%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- The line for one zone, or nil when there is nothing to say
local function LineFor(mapID)
    local z = ns.FishData.zones[mapID]
    if z then
        local state = ns.Logic.Classify(E, z.min, z.clean)
        local c = ns.CLASS_COLORS[state or "gray"]
        if not state then return ("|cff%sFishing %d / %d|r"):format(Hex(c), z.min, z.clean) end
        return ("|cff%sFishing %d / %d  ·  You: %d (%s)|r"):format(Hex(c), z.min, z.clean, E, ns.CLASS_STATE_TEXT[state])
    end
    local learned = ns.Logic.Learned(ns.db.learn[mapID])
    if learned and learned.observedMin then
        return ("|cff%sFishing: your data - caught at %d+|r"):format(Hex(ns.CLASS_COLORS.learned), learned.observedMin)
    end
end

local function Show(text)
    if text then
        label:SetText(text)
        holder:SetWidth(label:GetStringWidth() + 16)
        holder:Show()
    else
        holder:Hide()
    end
end

local function OnUpdate(self, dt)
    elapsed = elapsed + dt
    if elapsed < THROTTLE then return end
    elapsed = 0
    local sc = WorldMapFrame.ScrollContainer
    local mapID = WorldMapFrame:GetMapID()
    local hit
    if sc:IsMouseOver() then
        local x, y = sc:GetNormalizedCursorPosition()
        local info = x and C_Map.GetMapInfoAtPosition(mapID, x, y)
        hit = info and info.mapID
    end
    if hit == hovered then return end
    hovered = hit
    local line = hit and LineFor(hit)
    Show(line and (ns.Guide.ZoneName(hit) .. ":  " .. line))
end

function Map.Refresh()
    if not holder then return end
    holder:SetScript("OnUpdate", nil)
    hovered = nil
    if not (ns.db and ns.db.showMapSkill) then holder:Hide(); return end
    local mapID = WorldMapFrame:GetMapID()
    local info = mapID and C_Map.GetMapInfo(mapID)
    if not info then holder:Hide(); return end
    local _, eff = ns.Stats.EffectiveSkill()
    E = eff
    if info.mapType == ZONE_TYPE then
        Show(LineFor(mapID))
    elseif info.mapType == CONTINENT_TYPE then
        holder:Hide()
        -- the holder is hidden, so the OnUpdate runs on the always-shown driver
        Map.driver:SetScript("OnUpdate", OnUpdate)
        return
    else
        holder:Hide()
    end
    Map.driver:SetScript("OnUpdate", nil)
end

local function Create()
    local sc = WorldMapFrame.ScrollContainer
    holder = CreateFrame("Frame", nil, sc)
    holder:SetFrameLevel(sc:GetFrameLevel() + 20)
    holder:SetSize(200, 22)
    holder:SetPoint("BOTTOMLEFT", 8, 8)
    local bg = holder:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.6)
    label = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 8, 0)
    holder:Hide()
    -- Runs the continent hover check; hidden together with the map
    Map.driver = CreateFrame("Frame", nil, sc)
    hooksecurefunc(WorldMapFrame, "OnMapChanged", Map.Refresh)
end

local function Hook()
    if not WorldMapFrame or Map.hooked then return end
    Map.hooked = true
    WorldMapFrame:HookScript("OnShow", function()
        if not holder then Create() end
        Map.Refresh()
    end)
end

Hook()
ns.On("ADDON_LOADED", function(name)
    if name == "Blizzard_WorldMap" then Hook() end
end)
ns.Listen("OPTIONS", function() if holder and WorldMapFrame:IsShown() then Map.Refresh() end end)
ns.Listen("LEARN", function() if holder and WorldMapFrame:IsShown() then Map.Refresh() end end)
