-- Extreme Angler: static fishing data for the Fishing Guide.
-- Vanilla zones: the Classic fishing table (minimum skill to catch anything /
-- skill with no more escapes; negative minimums shown as 1). Keys are uiMapIDs,
-- names come from the game at runtime.
local ADDON, ns = ...
local FishData = {}
ns.FishData = FishData

-- Fish (Classic item IDs)
local SMALLFISH, MUD_SNAPPER, MACKEREL, ALBACORE = 6291, 6289, 6303, 6361
local CATFISH, SAGEFISH, LOCH_FRENZY, DEVIATE = 6308, 21071, 6317, 6522
local BLACKMOUTH, FIREFIN, GROUPER = 6358, 6359, 12238
local TROUT, COD, YELLOWTAIL = 8365, 6362, 4603
local MIGHTFISH, SQUID, BASS, STONESCALE = 13754, 13755, 13756, 13422
local REDGILL, NIGHTFIN, SUNSCALE, WHITESCALE, LIGHTNING = 13758, 13759, 13760, 13889, 13757
local GREATER_SAGEFISH = 21153

local function Z(min, clean, fish) return { min = min, clean = clean, fish = fish, src = "wowhead" } end

local START = { SMALLFISH, MUD_SNAPPER }
local START_COAST = { SMALLFISH, MACKEREL, MUD_SNAPPER }
local CITY = { SMALLFISH, MUD_SNAPPER, CATFISH }

FishData.zones = {
    -- 1 / 25
    [1429] = Z(1, 25, START),          -- Elwynn Forest
    [1426] = Z(1, 25, START),          -- Dun Morogh
    [1438] = Z(1, 25, START_COAST),    -- Teldrassil
    [1411] = Z(1, 25, START_COAST),    -- Durotar
    [1412] = Z(1, 25, START),          -- Mulgore
    [1420] = Z(1, 25, START),          -- Tirisfal Glades
    -- 1 / 75
    [1453] = Z(1, 75, CITY),           -- Stormwind City
    [1455] = Z(1, 75, CITY),           -- Ironforge
    [1457] = Z(1, 75, CITY),           -- Darnassus
    [1454] = Z(1, 75, CITY),           -- Orgrimmar
    [1456] = Z(1, 75, CITY),           -- Thunder Bluff
    [1458] = Z(1, 75, CITY),           -- Undercity
    [1436] = Z(1, 75, { MACKEREL, ALBACORE, BLACKMOUTH, SMALLFISH, MUD_SNAPPER, CATFISH }), -- Westfall
    [1432] = Z(1, 75, { SMALLFISH, MUD_SNAPPER, CATFISH, LOCH_FRENZY, SAGEFISH }),          -- Loch Modan
    [1421] = Z(1, 75, { SMALLFISH, MUD_SNAPPER, CATFISH, MACKEREL, ALBACORE, BLACKMOUTH, SAGEFISH }), -- Silverpine Forest
    [1413] = Z(1, 75, { MUD_SNAPPER, CATFISH, MACKEREL, ALBACORE, BLACKMOUTH, DEVIATE }),   -- The Barrens
    [1439] = Z(1, 75, { MACKEREL, ALBACORE, BLACKMOUTH, GROUPER, MUD_SNAPPER, CATFISH }),   -- Darkshore
    -- 55 / 130
    [1433] = Z(55, 130, { CATFISH, MUD_SNAPPER, SAGEFISH }),                          -- Redridge Mountains
    [1431] = Z(55, 130, { CATFISH, MUD_SNAPPER }),                                    -- Duskwood
    [1437] = Z(55, 130, { CATFISH, MUD_SNAPPER, FIREFIN, BLACKMOUTH, ALBACORE }),     -- Wetlands
    [1424] = Z(55, 130, { CATFISH, MUD_SNAPPER, SAGEFISH, FIREFIN, BLACKMOUTH }),     -- Hillsbrad Foothills
    [1440] = Z(55, 130, { CATFISH, MUD_SNAPPER, SAGEFISH, FIREFIN, BLACKMOUTH }),     -- Ashenvale
    [1442] = Z(55, 130, { CATFISH, MUD_SNAPPER, SAGEFISH, FIREFIN }),                 -- Stonetalon Mountains
    -- 130 / 205
    [1441] = Z(130, 205, { FIREFIN, BLACKMOUTH, YELLOWTAIL }),                        -- Thousand Needles
    [1416] = Z(130, 205, { CATFISH, TROUT }),                                         -- Alterac Mountains
    [1417] = Z(130, 205, { CATFISH, TROUT, FIREFIN, BLACKMOUTH, COD }),               -- Arathi Highlands
    [1443] = Z(130, 205, { FIREFIN, BLACKMOUTH, COD, YELLOWTAIL, CATFISH, TROUT }),   -- Desolace
    [1445] = Z(130, 205, { FIREFIN, BLACKMOUTH, COD, YELLOWTAIL, CATFISH, TROUT }),   -- Dustwallow Marsh
    [1434] = Z(130, 205, { YELLOWTAIL, FIREFIN, BLACKMOUTH, COD, CATFISH, TROUT }),   -- Stranglethorn Vale
    [1435] = Z(130, 205, { CATFISH, TROUT }),                                         -- Swamp of Sorrows
    -- 205 / 280
    [1444] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE, TROUT, YELLOWTAIL, MIGHTFISH, BASS, SQUID }), -- Feralas
    [1446] = Z(205, 280, { MIGHTFISH, SQUID, BASS, YELLOWTAIL, STONESCALE, COD, FIREFIN }),         -- Tanaris
    [1425] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE, TROUT, MIGHTFISH, SQUID }),                 -- The Hinterlands
    [1447] = Z(205, 280, { MIGHTFISH, SQUID, BASS, YELLOWTAIL, STONESCALE, COD, REDGILL }),         -- Azshara
    [1449] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE }),                                          -- Un'Goro Crater
    [1448] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE, TROUT }),                                   -- Felwood
    [1422] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE, TROUT }),                                   -- Western Plaguelands
    [1450] = Z(205, 280, { REDGILL, NIGHTFIN, SUNSCALE, GREATER_SAGEFISH }),                        -- Moonglade
    -- 330 / 425
    [1423] = Z(330, 425, { REDGILL, NIGHTFIN, SUNSCALE, WHITESCALE, LIGHTNING }),     -- Eastern Plaguelands
    [1452] = Z(330, 425, { REDGILL, NIGHTFIN, SUNSCALE, WHITESCALE, LIGHTNING }),     -- Winterspring
    [1451] = Z(330, 425, { REDGILL, NIGHTFIN, SUNSCALE, WHITESCALE }),                -- Silithus
    [1430] = Z(330, 425, { REDGILL, NIGHTFIN, SUNSCALE }),                            -- Deadwind Pass
}

-- WoW Forever's new zones: no public fishing data yet, learned from catches.
FishData.newZones = {
    2548, -- Riverglades
    2652, -- Shen'dralas
    2521, -- Zephras Isle
    2482, -- Mount Hyjal
}

-- Community reports shown on a zone's row (not thresholds)
FishData.notes = {
    [2548] = "Community report: Powderfuse Port, about 210 skill with a lure",
}

-- Fishing skill bonus of poles and lures
FishData.poles = {
    [6256] = 0,   -- Fishing Pole
    [12225] = 3,  -- Blump Family Fishing Pole
    [6365] = 5,   -- Strong Fishing Pole
    [6366] = 15,  -- Darkwood Fishing Pole
    [6367] = 20,  -- Big Iron Fishing Pole
    [19022] = 25, -- Nat Pagle's Extreme Angler FC-5000
    [19970] = 35, -- Arcanite Fishing Pole
}
FishData.lures = {
    [6529] = 25,  -- Shiny Bauble
    [6530] = 50,  -- Nightcrawlers
    [6811] = 50,  -- Aquadynamic Fish Lens
    [6532] = 75,  -- Bright Baubles
    [7307] = 75,  -- Flesh Eating Worm
    [6533] = 100, -- Aquadynamic Fish Attractor
}
