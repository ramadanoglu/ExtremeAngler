-- A fish caught in a zone that already has many items must be remembered:
-- it is new once, not on every catch
function test_stats_new_item_kept_in_full_zone()
  local handlers, listeners, fired = {}, {}, {}
  local oldNs, oldTime, oldZone = ns, GetTime, GetRealZoneText
  local items = {}
  for i = 1, 15 do items[i] = i + 1 end
  ns = {
    Logic = oldNs.Logic, FishData = oldNs.FishData, fishing = true,
    db = { bites = {}, learn = {}, stats = { casts = 0, catches = 0, items = {}, names = {},
      zones = { ["The Barrens"] = { catches = 100, items = items } } } },
    On = function(e, f) handlers[e] = f end,
    Listen = function(e, f) listeners[e] = listeners[e] or {}; table.insert(listeners[e], f) end,
    Fire = function(e, ...) if e == "CATCH" then fired[#fired + 1] = { ... } end end,
  }
  GetTime = function() return 100 end
  GetRealZoneText = function() return "The Barrens" end
  local ok, err = pcall(function()
    load_module("Stats")
    for _ = 1, 2 do
      for _, f in ipairs(listeners.FISH_START) do f() end
      handlers.CHAT_MSG_LOOT("You receive loot: |Hitem:6303::|h[Raw Slitherskin Mackerel]|h.")
    end
  end)
  ns, GetTime, GetRealZoneText = oldNs, oldTime, oldZone
  if not ok then error(err, 0) end
  eq(#fired, 2, "catches")
  eq(fired[1][3], true, "first is new in zone")
  eq(fired[2][3], false, "second is not new")
  eq(items[6303], 2, "count")
  eq(items[1], 2, "older items kept")
end
