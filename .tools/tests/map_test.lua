-- Map.lua with minimal WoW stubs: turning the option off must stop the hover check
local function Stub()
  local o = { scripts = {} }
  function o:SetScript(k, f) self.scripts[k] = f end
  function o:GetScript(k) return self.scripts[k] end
  function o:HookScript(k, f) self.scripts[k] = f end
  local noop = function() end
  for _, m in ipairs({ "Hide", "Show", "SetSize", "SetPoint", "SetFrameLevel", "SetWidth", "SetAllPoints", "SetColorTexture", "SetText" }) do o[m] = noop end
  function o:GetFrameLevel() return 1 end
  function o:GetStringWidth() return 10 end
  function o:IsShown() return true end
  function o:IsMouseOver() return false end
  function o:CreateTexture() return Stub() end
  function o:CreateFontString() return Stub() end
  return o
end

function test_map_option_off_stops_hover()
  CreateFrame = function() return Stub() end
  hooksecurefunc = function() end
  WorldMapFrame = Stub()
  WorldMapFrame.ScrollContainer = Stub()
  WorldMapFrame.GetMapID = function() return 1 end
  C_Map = { GetMapInfo = function(id) return { mapType = 2, name = "Continent" } end }
  ns.db = { showMapSkill = true, learn = {} }
  ns.On, ns.Listen = function() end, function() end
  ns.Stats = { EffectiveSkill = function() return 100, 100, 0, 0 end }
  load_module("Map")
  WorldMapFrame.scripts.OnShow()                 -- first open on a continent map
  assert(ns.Map.driver:GetScript("OnUpdate"), "hover check should run on a continent")
  ns.db.showMapSkill = false
  ns.Map.Refresh()
  eq(ns.Map.driver:GetScript("OnUpdate"), nil, "hover check after option off")
end
