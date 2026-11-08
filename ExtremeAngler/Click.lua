-- Extreme Angler: double right-click to cast (optional, off by default).
-- On the second right-click on the game world, the right mouse button is bound
-- for that one release to a secure button running the same Smart Cast logic as
-- the fishing key (equip pole / apply lure / cast). Right-clicking units, NPCs,
-- the bobber and UI frames is never affected.
local ADDON, ns = ...

local DOUBLE_CLICK = 0.4 -- seconds between the two clicks

local mouseBtn = CreateFrame("Button", "ExtremeAnglerMouseButton", UIParent, "SecureActionButtonTemplate")
mouseBtn:RegisterForClicks("AnyUp")
mouseBtn:SetAttribute("type", "macro")
-- The button only ever sees the release (it is bound after the press). With
-- "cast on key down" on, a plain release is ignored; pressAndHoldAction makes the
-- release run "typerelease" whatever that setting is.
mouseBtn:SetAttribute("pressAndHoldAction", true)
mouseBtn:SetAttribute("typerelease", "macro")
mouseBtn:SetAttribute("macrotext", "/cast " .. ns.FISHING_NAME)

local owner = CreateFrame("Frame")
local armed = false

local function Disarm()
    if armed and not InCombatLockdown() then
        ClearOverrideBindings(owner)
        armed = false
    end
end

mouseBtn:SetScript("PreClick", function(self)
    if InCombatLockdown() or not ns.db then return end
    self:SetAttribute("macrotext", ns.Gear.BuildMacro())end)
mouseBtn:SetScript("PostClick", function() C_Timer.After(0, Disarm) end)

local function OverWorld()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        local f = foci and foci[1]
        return f == nil or f == WorldFrame
    end
    if GetMouseFocus then
        local f = GetMouseFocus()
        return f == nil or f == WorldFrame
    end
    return false
end

-- Only offer a cast when one can actually happen
local function CanFish()
    if ns.Gear.EquippedPoleSlot() then return true end
    return ns.db.poleSwap and ns.Gear.FindPoleInBags() ~= nil
end

local lastDown = 0

ns.On("GLOBAL_MOUSE_DOWN", function(button)
    if button ~= "RightButton" then return end
    local db = ns.db
    if not db or not db.enabled or not db.doubleClick or ns.fishing or InCombatLockdown() then
        lastDown = 0
        return
    end
    local now = GetTime()
    if now - lastDown <= DOUBLE_CLICK and OverWorld() and not UnitExists("mouseover")
        and not IsMounted() and CanFish() then
        lastDown = 0
        SetOverrideBindingClick(owner, true, "BUTTON2", "ExtremeAnglerMouseButton")
        armed = true
        C_Timer.After(1, Disarm) -- safety: never leave the right button bound
    else
        lastDown = now
    end
end)
