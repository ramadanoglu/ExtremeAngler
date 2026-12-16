-- Classic skin: the metal frame's corners have a fixed size, so frames shorter than
-- two corners must get the thin border instead (else the corners stick out).
local function Stub()
  local f = { h = 0, scripts = {} }
  return setmetatable(f, { __index = function(_, k)
    if k == "SetSize" then return function(s, _, h) s.h = h end end
    if k == "SetHeight" then return function(s, h)
      s.h = h
      if s.scripts.OnSizeChanged then s.scripts.OnSizeChanged(s) end
    end end
    if k == "GetHeight" then return function(s) return s.h end end
    if k == "GetFrameLevel" then return function() return 1 end end
    if k == "SetBackdrop" then return function(s, b) s.backdrop = b end end
    if k == "HookScript" then return function(s, n, fn) s.scripts[n] = fn end end
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if type(k) == "string" and k:match("^%u") then return function() return Stub() end end
  end })
end

function test_classic_short_frames_use_thin_border()
  local saved = ns
  local chrome
  ns = { db = { skin = "classic" }, Listen = function() end, On = function() end, Stats = {}, Logic = saved.Logic }
  CreateFrame = function() return Stub() end
  UIParent = Stub()
  NineSliceLayouts = { SimplePanelTemplate = {} }
  NineSliceUtil = { ApplyLayoutByName = function(c)
    chrome = c
    c.TopLeftCorner, c.BottomLeftCorner = Stub(), Stub()
    c.TopLeftCorner.h, c.BottomLeftCorner.h = 32, 32
  end }
  local ok, err = pcall(function()
    load_module("UI")
    local f = Stub(); f.h = 30
    ns.UI.SetFlatBackdrop(f, 0.75)
    eq(chrome.shown, false, "short: metal hidden"); eq(f.backdrop ~= nil, true, "short: thin border")
    eq(f.backdrop.edgeSize * 2 <= 28, true, "thin border fits the shortest card")
    f:SetHeight(100)
    eq(chrome.shown, true, "tall: metal shown"); eq(f.backdrop, nil, "tall: no backdrop")
    f:SetHeight(28)
    eq(chrome.shown, false, "collapsed: metal hidden"); eq(f.backdrop ~= nil, true, "collapsed: thin border")
  end)
  ns = saved
  CreateFrame, UIParent, NineSliceLayouts, NineSliceUtil = nil, nil, nil, nil
  if not ok then error(err, 0) end
end
