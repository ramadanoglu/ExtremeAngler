-- Extreme Angler: Fishing Guide window (zones by fishing skill, fish search).
-- Created on first open; only refreshes while shown. Display only, no actions.
local ADDON, ns = ...
local Guide = {}
ns.Guide = Guide

local W, H = 500, 460
local PAD = 12
local ROW_H = 22
local ICONS = 4

ns.CLASS_COLORS = {
    red = { 1, 0.3, 0.3 },
    yellow = { 1, 0.82, 0 },
    green = { 0.3, 1, 0.4 },
    gray = { 0.6, 0.6, 0.6 },
    learned = { 0.4, 0.7, 1 },
}
local COLORS = ns.CLASS_COLORS
local STATE_TEXT = { red = "too low", yellow = "escapes likely", green = "good", gray = "easy" }
ns.CLASS_STATE_TEXT = STATE_TEXT

local GetItemNameByID = C_Item and C_Item.GetItemNameByID
local GetItemIconByID = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetItemQualityByID = C_Item and C_Item.GetItemQualityByID

local frame, tab, search, selectedFish
local zoneRows, fishRows = {}, {}

-- ---------- Shared helpers (also used by Map.lua) ----------
function Guide.ZoneName(mapID)
    local info = C_Map and C_Map.GetMapInfo(mapID)
    return info and info.name or ("Map " .. mapID)
end

-- "caught at 175+, no escapes at 200+ (your data)"
function Guide.LearnedText(learned)
    if not learned then return nil end
    local parts = {}
    if learned.observedMin then parts[#parts + 1] = ("caught at %d+"):format(learned.observedMin) end
    if learned.observedClean then parts[#parts + 1] = ("no escapes at %d+"):format(learned.observedClean) end
    if #parts == 0 then parts[1] = ("%d casts, nothing caught"):format(learned.casts) end
    local text = table.concat(parts, ", ") .. " (your data)"
    if learned.fewSamples then text = text .. " - few samples" end
    return text
end

local pending = {}
local refreshQueued = false
local function QueueRefresh()
    if refreshQueued or not (frame and frame:IsShown()) then return end
    refreshQueued = true
    C_Timer.After(0.3, function()
        refreshQueued = false
        if frame and frame:IsShown() then Guide.Refresh() end
    end)
end

-- name, icon, r, g, b; asks the client to load uncached items, then refreshes
local function ItemInfo(id)
    local name = GetItemNameByID and GetItemNameByID(id)
    if not name and not pending[id] and Item and Item.CreateFromItemID then
        pending[id] = true
        Item:CreateFromItemID(id):ContinueOnItemLoad(QueueRefresh)
    end
    local q = GetItemQualityByID and GetItemQualityByID(id)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    local icon = GetItemIconByID and GetItemIconByID(id) or 134400
    if c then return name or "...", icon, c.r, c.g, c.b end
    return name or "...", icon, 1, 1, 1
end

local function Rows()
    return ns.Logic.ZoneList(ns.FishData.zones, ns.FishData.newZones, ns.db.learn)
end

local function ZoneFish(row)
    local z = ns.FishData.zones[row.mapID]
    if z then return z.fish end
    local list = {}
    local learned = ns.db.learn[row.mapID]
    if learned and learned.items then
        for id in pairs(learned.items) do list[#list + 1] = id end
        table.sort(list, function(a, b) return learned.items[a] > learned.items[b] end)
    end
    return list
end

local function SourceText(row)
    if row.src == "wowhead" then return "Source: Wowhead (Classic)" end
    if row.src == "community" then return "Source: community report" end
    if row.learned then return "Source: your data" end
    return "No data yet"
end

-- ---------- Window ----------
local function Create()
    local UI = ns.UI
    frame = CreateFrame("Frame", "ExtremeAnglerGuide", UIParent, "BackdropTemplate")
    frame:Hide() -- new frames start shown; ToggleGuide shows it right after
    frame:SetSize(W, H)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        ns.db.guidePos = { point, relPoint, x, y }
    end)
    local p = ns.db.guidePos or { "CENTER", "CENTER", 0, 40 }
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    tinsert(UISpecialFrames, "ExtremeAnglerGuide")

    -- All content lives in a fixed W x H box; the window grows around it on the
    -- classic skin so the thick dialog border never covers anything
    local box = CreateFrame("Frame", nil, frame)
    box:SetSize(W, H)
    box:SetPoint("CENTER")
    UI.SetFlatBackdrop(frame, 0.95, nil, function(self, skin)
        self:SetSize(W + skin.margin * 2, H + skin.margin * 2)
    end, true)

    local accent = frame:CreateTexture(nil, "BORDER")
    accent:SetColorTexture(UI.ACCENT[1], UI.ACCENT[2], UI.ACCENT[3], 0.9)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    UI.SetSkinAccent(frame, accent)

    local title = UI.Text(box, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -10)
    title:SetText("Fishing Guide")
    UI.OnSkinChange(function(skin) title:SetTextColor(skin.title[1], skin.title[2], skin.title[3]) end)

    -- Parented to the window itself (the close button hides its parent), placed
    -- inside the content box; the tabs line up on its centre, level with the title
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -4)

    local function TabButton(label, key, anchor)
        local b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
        b:SetSize(64, 20)
        b:SetText(label)
        b:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
        b:SetScript("OnClick", function() tab = key; Guide.Refresh() end)
        return b
    end
    frame.fishTab = TabButton("Fish", "fish", close)
    frame.zonesTab = TabButton("Zones", "zones", frame.fishTab)

    frame.skill = UI.Text(box, "GameFontHighlight")
    frame.skill:SetPoint("TOPLEFT", PAD, -36)
    frame.best = UI.Text(box, "GameFontHighlightSmall")
    frame.best:SetPoint("TOPLEFT", PAD, -54)
    frame.best:SetWidth(W - PAD * 2)

    -- Column headers (zones tab)
    frame.cols = CreateFrame("Frame", nil, box)
    frame.cols:SetPoint("TOPLEFT", PAD, -74)
    frame.cols:SetSize(W - PAD * 2, 16)
    local function Col(text, x, justify, width)
        local fs = UI.Text(frame.cols, "GameFontNormalSmall", justify)
        fs:SetPoint("LEFT", x, 0)
        if width then fs:SetWidth(width) end
        fs:SetText(text)
    end
    Col("Zone", 18)
    Col("Min", 190, "RIGHT", 40)
    Col("No escape", 236, "RIGHT", 64)
    Col("Fish", 320)

    -- Search box (fish tab)
    frame.search = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
    frame.search:SetSize(200, 20)
    frame.search:SetPoint("TOPLEFT", PAD + 6, -72)
    frame.search:SetAutoFocus(false)
    frame.search:SetScript("OnTextChanged", function(self)
        search = self:GetText():lower()
        Guide.Refresh()
    end)
    frame.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.searchHint = UI.Text(box, "GameFontDisableSmall")
    frame.searchHint:SetPoint("LEFT", frame.search, "RIGHT", 8, 0)
    frame.searchHint:SetText("Search fish, click one to see its zones")

    frame.scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    frame.scroll:SetPoint("TOPLEFT", PAD, -94)
    frame.scroll:SetPoint("BOTTOMRIGHT", -30, PAD)
    frame.content = CreateFrame("Frame", nil, frame.scroll)
    frame.content:SetSize(W - PAD - 30, 10)
    frame.scroll:SetScrollChild(frame.content)

    frame:SetScript("OnShow", function() Guide.Refresh() end)
    tab = "zones"
end

-- ---------- Zones tab ----------
local function IconOnEnter(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:Show()
end

local function ZoneRowOnEnter(self)
    local row = self.data
    if not row then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(Guide.ZoneName(row.mapID), 1, 1, 1)
    GameTooltip:AddLine(SourceText(row), 0.7, 0.7, 0.7)
    if row.min then
        GameTooltip:AddLine(("Fishing %d to catch, %d for no escapes"):format(row.min, row.clean), 1, 0.82, 0)
    end
    local note = ns.FishData.notes[row.mapID]
    if note then GameTooltip:AddLine(note, 0.4, 0.7, 1, true) end
    local fish = ZoneFish(row)
    if #fish > 0 then
        GameTooltip:AddLine(" ")
        for _, id in ipairs(fish) do
            local name, _, r, g, b = ItemInfo(id)
            GameTooltip:AddLine(name, r, g, b)
        end
    end
    if row.learned then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(("Your data: %d casts, %d caught, %d escapes"):format(
            row.learned.casts, row.learned.catches, row.learned.escapes), 0.4, 0.7, 1)
        GameTooltip:AddLine(Guide.LearnedText(row.learned), 0.4, 0.7, 1, true)
    end
    GameTooltip:Show()
end

local function ZoneRow(i)
    local r = zoneRows[i]
    if r then return r end
    local UI = ns.UI
    r = CreateFrame("Frame", nil, frame.content)
    r:SetSize(W - PAD - 34, ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:EnableMouse(true)
    r:SetScript("OnEnter", ZoneRowOnEnter)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints()
    UI.OnSkinChange(function(skin)
        local c = skin.accentColor
        r.hl:SetColorTexture(c[1], c[2], c[3], skin.highlight)
    end)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("LEFT", 4, 0)
    r.dot:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.name = UI.Text(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 18, 0)
    r.name:SetWidth(170)
    r.min = UI.Text(r, "GameFontHighlightSmall", "RIGHT")
    r.min:SetPoint("LEFT", 190, 0)
    r.min:SetWidth(40)
    r.clean = UI.Text(r, "GameFontHighlightSmall", "RIGHT")
    r.clean:SetPoint("LEFT", 236, 0)
    r.clean:SetWidth(64)
    r.info = UI.Text(r, "GameFontHighlightSmall")
    r.info:SetPoint("LEFT", 236, 0)
    r.info:SetWidth(W - PAD - 34 - 236)
    r.icons = {}
    for k = 1, ICONS do
        local b = CreateFrame("Frame", nil, r)
        b:SetSize(18, 18)
        b:SetPoint("LEFT", 320 + (k - 1) * 22, 0)
        b:EnableMouse(true)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetScript("OnEnter", IconOnEnter)
        b:SetScript("OnLeave", GameTooltip_Hide)
        r.icons[k] = b
    end
    zoneRows[i] = r
    return r
end

local function RenderZones(rows, E, here)
    for i, row in ipairs(rows) do
        local r = ZoneRow(i)
        r.data = row
        r.hl:SetShown(row.mapID == here)
        r.name:SetText(Guide.ZoneName(row.mapID))
        local state = ns.Logic.Classify(E, row.min, row.clean)
        local c
        for k = 1, ICONS do r.icons[k]:Hide() end
        if row.min then
            c = COLORS[state] or COLORS.gray
            r.min:SetText(row.min); r.clean:SetText(row.clean)
            r.min:Show(); r.clean:Show(); r.info:Hide()
            local fish = ZoneFish(row)
            for k = 1, math.min(ICONS, #fish) do
                local _, icon = ItemInfo(fish[k])
                r.icons[k].itemID = fish[k]
                r.icons[k].tex:SetTexture(icon)
                r.icons[k]:Show()
            end
        else
            r.min:SetText("?"); r.clean:Hide(); r.min:Show(); r.info:Show()
            if row.learned then
                c = COLORS.learned
                r.info:SetText(Guide.LearnedText(row.learned))
                r.info:SetTextColor(c[1], c[2], c[3])
            else
                c = COLORS.gray
                r.info:SetText(ns.FishData.notes[row.mapID] or "No data yet")
                r.info:SetTextColor(0.6, 0.6, 0.6)
            end
        end
        r.dot:SetVertexColor(c[1], c[2], c[3])
        r.name:SetTextColor(c[1], c[2], c[3])
        r:Show()
    end
    for i = #rows + 1, #zoneRows do zoneRows[i]:Hide() end
    return #rows
end

-- ---------- Fish tab ----------
local function FishRowOnClick(self)
    if self.itemID then
        selectedFish = (selectedFish ~= self.itemID) and self.itemID or nil
        Guide.Refresh()
    end
end

local function FishRow(i)
    local r = fishRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.content)
    r:SetSize(W - PAD - 34, ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    ns.UI.OnSkinChange(function(skin)
        local c = skin.accentColor
        r:GetHighlightTexture():SetVertexColor(c[1], c[2], c[3], skin.highlight * 0.6)
    end)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", 2, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.text = ns.UI.Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 26, 0)
    r.text:SetWidth(W - PAD - 70)
    r:SetScript("OnClick", FishRowOnClick)
    r:SetScript("OnEnter", IconOnEnter)
    r:SetScript("OnLeave", GameTooltip_Hide)
    fishRows[i] = r
    return r
end

local fishList = {}
local function RenderFish(rows, E)
    local index = ns.Logic.FishIndex(ns.FishData.zones, ns.db.learn)
    local byMap = {}
    for _, row in ipairs(rows) do byMap[row.mapID] = row end
    for i = #fishList, 1, -1 do fishList[i] = nil end
    for id in pairs(index) do
        local name = ItemInfo(id)
        if not search or search == "" or name:lower():find(search, 1, true) then
            fishList[#fishList + 1] = id
        end
    end
    table.sort(fishList, function(a, b) return ItemInfo(a) < ItemInfo(b) end)

    local n = 0
    for _, id in ipairs(fishList) do
        n = n + 1
        local r = FishRow(n)
        local name, icon, cr, cg, cb = ItemInfo(id)
        r.itemID = id
        r.icon:SetTexture(icon); r.icon:Show()
        r.text:SetText(name)
        r.text:SetTextColor(cr, cg, cb)
        r:Show()
        if id == selectedFish then
            for _, mapID in ipairs(index[id]) do
                n = n + 1
                local zr = FishRow(n)
                local row = byMap[mapID]
                zr.itemID = nil
                zr.icon:Hide()
                local text, c
                if row and row.min then
                    c = COLORS[ns.Logic.Classify(E, row.min, row.clean) or "gray"]
                    text = ("    %s   %d / %d"):format(Guide.ZoneName(mapID), row.min, row.clean)
                else
                    c = COLORS.learned
                    text = ("    %s   %s"):format(Guide.ZoneName(mapID),
                        Guide.LearnedText(row and row.learned) or "your data")
                end
                zr.text:SetText(text)
                zr.text:SetTextColor(c[1], c[2], c[3])
                zr:Show()
            end
        end
    end
    for i = n + 1, #fishRows do fishRows[i]:Hide() end
    if n == 0 then
        local r = FishRow(1)
        r.itemID = nil
        r.icon:Hide()
        r.text:SetText("No fish found.")
        r.text:SetTextColor(0.6, 0.6, 0.6)
        r:Show()
        n = 1
    end
    return n
end

-- ---------- Refresh ----------
function Guide.Refresh()
    if not (frame and frame:IsShown()) then return end
    local rank, E, pole, lure = ns.Stats.EffectiveSkill()
    if not rank then
        frame.skill:SetText("Fishing not learned")
    elseif pole + lure > 0 then
        frame.skill:SetFormattedText("Your skill: |cffffffff%d|r  |cff999999·|r  with your best pole + lure: |cff40b8ff%d|r", rank, E)
    else
        frame.skill:SetFormattedText("Your skill: |cffffffff%d|r", rank)
    end

    local rows = Rows()
    local best = E and ns.Logic.BestForYou(rows, E, 3) or {}
    local names = {}
    for i, row in ipairs(best) do names[i] = Guide.ZoneName(row.mapID) end
    frame.best:SetText("Best for you now: |cff4dff66" .. (#names > 0 and table.concat(names, ", ") or "-") .. "|r")

    local zones = tab == "zones"
    frame.cols:SetShown(zones)
    frame.search:SetShown(not zones)
    frame.searchHint:SetShown(not zones)
    frame.zonesTab:SetEnabled(not zones)
    frame.fishTab:SetEnabled(zones)
    local n
    if zones then
        for _, r in ipairs(fishRows) do r:Hide() end
        n = RenderZones(rows, E, ns.Stats.ZoneMapID())
    else
        for _, r in ipairs(zoneRows) do r:Hide() end
        n = RenderFish(rows, E)
    end
    frame.content:SetHeight(math.max(10, n * ROW_H))
end

function ns.ToggleGuide()
    if not frame then Create() end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end
ExtremeAngler_ToggleGuide = function() ns.ToggleGuide() end
BINDING_NAME_EXTREMEANGLER_GUIDE = "Toggle Fishing Guide"

ns.Listen("LEARN", QueueRefresh)
ns.Listen("SKILL_UP", QueueRefresh)
ns.On("ZONE_CHANGED_NEW_AREA", QueueRefresh)
ns.On("BAG_UPDATE_DELAYED", QueueRefresh)
