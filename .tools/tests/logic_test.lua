function test_bucket() eq(Logic.Bucket(0), 0); eq(Logic.Bucket(24), 0); eq(Logic.Bucket(25), 25); eq(Logic.Bucket(167), 150) end

function test_record_counts()
  local L = {}
  Logic.Record(L, 1, 160, "cast"); Logic.Record(L, 1, 160, "cast"); Logic.Record(L, 1, 160, "escape"); Logic.Record(L, 1, 170, "catch")
  eq(L[1][150].c, 2); eq(L[1][150].e, 1); eq(L[1][150].k, 1)
end

function test_recorditem_skips_junk()
  local L = {}
  Logic.RecordItem(L, 1, 999, 1, 0)
  eq(L[1] and L[1].items and L[1].items[999], nil)
end

function test_recorditem_prunes_to_15()
  local L = {}
  for id = 1, 16 do Logic.RecordItem(L, 1, id, id, 1) end -- item 1 has the lowest count
  local n = 0
  for _ in pairs(L[1].items) do n = n + 1 end
  eq(n, 15); eq(L[1].items[1], nil); eq(L[1].items[16], 16)
end

function test_learned_values()
  local z = { [100] = { c = 12, k = 4, e = 6 }, [150] = { c = 10, k = 10, e = 0 }, [175] = { c = 3, k = 3, e = 0 }, items = {} }
  local r = Logic.Learned(z)
  eq(r.observedMin, 100); eq(r.observedClean, 150); eq(r.casts, 25); eq(r.catches, 17); eq(r.escapes, 6); eq(r.fewSamples, false)
end

function test_learned_nil_when_empty() eq(Logic.Learned(nil), nil); eq(Logic.Learned({ items = {} }), nil) end

function test_classify()
  eq(Logic.Classify(100, 130, 205), "red"); eq(Logic.Classify(130, 130, 205), "yellow")
  eq(Logic.Classify(205, 130, 205), "green"); eq(Logic.Classify(279, 130, 205), "green"); eq(Logic.Classify(280, 130, 205), "gray")
end

function test_classify_nil_skill() eq(Logic.Classify(nil, 130, 205), nil); eq(Logic.Classify(150, nil, nil), nil) end

function test_bestbonus()
  eq(Logic.BestBonus({ 6256, 6367 }, { [6256] = 0, [6367] = 20 }), 20)
  eq(Logic.BestBonus({}, { [1] = 5 }), 0)
end

function test_zonelist_union_and_order()
  local zones = { [10] = { min = 55, clean = 130 }, [11] = { min = 1, clean = 25 } }
  local learn = { [20] = { [175] = { c = 5, k = 5, e = 0 } } }
  local rows = Logic.ZoneList(zones, { 20, 30 }, learn)
  eq(#rows, 4); eq(rows[1].mapID, 11); eq(rows[2].mapID, 10); eq(rows[3].mapID, 20); eq(rows[4].mapID, 30)
end

function test_zonelist_static_wins()
  local rows = Logic.ZoneList({ [10] = { min = 55, clean = 130 } }, {}, { [10] = { [25] = { c = 5, k = 5, e = 0 } } })
  eq(rows[1].min, 55); eq(rows[1].learned.observedMin, 25)
end

function test_bestforyou()
  local rows = Logic.ZoneList({ [1] = { min = 1, clean = 25 }, [2] = { min = 55, clean = 130 }, [3] = { min = 100, clean = 150 }, [4] = { min = 130, clean = 205 } }, {}, {})
  local best = Logic.BestForYou(rows, 160, 3)
  eq(#best, 2); eq(best[1].mapID, 3); eq(best[2].mapID, 2) -- 1 is gray (160 >= 25+75), 4 is yellow
end

function test_fishindex()
  local idx = Logic.FishIndex({ [10] = { fish = { 6291 } } }, { [20] = { items = { [6291] = 3, [6308] = 1 } } })
  eq(#idx[6291], 2); eq(idx[6308][1], 20)
end

function test_data_sane()
  assert(ns.FishData and next(ns.FishData.zones), "no zone data")
  for id, z in pairs(ns.FishData.zones) do
    assert(type(id) == "number" and z.min and z.clean and z.min <= z.clean and #z.fish >= 1 and #z.fish <= 8, "zone " .. id)
    assert(z.src == "wowhead" or z.src == "community", "src " .. id)
  end
  for _, id in ipairs(ns.FishData.newZones) do
    assert(not ns.FishData.zones[id] or ns.FishData.zones[id].src == "community", "newZone " .. id)
  end
  for _, t in ipairs({ ns.FishData.poles, ns.FishData.lures }) do
    for id, b in pairs(t) do assert(type(id) == "number" and type(b) == "number", "bonus " .. tostring(id)) end
  end
end
