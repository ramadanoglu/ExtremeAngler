-- Logic.ZoneOf walks from a sub-map up to its zone, never to a continent
local MAPS = {
  [1] = { mapType = 2, parentMapID = 0 },   -- continent
  [10] = { mapType = 3, parentMapID = 1 },  -- zone
  [11] = { mapType = 5, parentMapID = 10 }, -- cave in the zone
  [12] = { mapType = 4, parentMapID = 1 },  -- dungeon directly under the continent
}
local function Info(id) return MAPS[id] end

function test_zoneof_zone() eq(Logic.ZoneOf(10, Info), 10) end
function test_zoneof_submap_goes_to_zone() eq(Logic.ZoneOf(11, Info), 10) end
function test_zoneof_never_continent() eq(Logic.ZoneOf(12, Info), nil); eq(Logic.ZoneOf(1, Info), nil) end
function test_zoneof_unknown() eq(Logic.ZoneOf(nil, Info), nil); eq(Logic.ZoneOf(99, Info), nil) end
