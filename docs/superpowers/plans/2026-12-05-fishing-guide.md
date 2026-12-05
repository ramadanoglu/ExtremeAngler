# Fishing Guide + World Map Skill Labels Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An in-addon Fishing Guide (zones by fishing skill, fish search) and a fishing-skill line on the world map, with static vanilla data plus per-player learned data for WoW Forever's new zones.

**Architecture:** Static data (`Data.lua`) and pure, WoW-API-free logic (`Logic.lua`) are unit-tested under Node with the fengari Lua VM. `Stats.lua` records casts/catches/escapes per uiMapID and skill bucket into `ns.db.learn`. `Guide.lua` (window) and `Map.lua` (map line) only render what `Logic` returns. All new code follows the existing module pattern (`local ADDON, ns = ...`, `ns.On`, `ns.Listen`, `ns.Fire`).

**Tech Stack:** Lua 5.1 (WoW Forever client 1.60.1, Interface 16001, mainline-style API), Node + luaparse (existing syntax check), fengari (new, tests only).

**Spec:** `docs/superpowers/specs/2026-12-05-fishing-guide-design.md` (read it first; it is in Turkish).

## Global Constraints

- All in-game text is English. No Turkish strings in Lua.
- No automation: the guide and map only display information. No waypoints, no movement, no casting.
- Learned or community values are always labelled with their source ("your data", "community report") and never coloured red/yellow/green or recommended.
- Nothing is built until it is needed: the Guide window is created on first open; the map hook does no work while the map is closed or the option is off.
- Static zone data is keyed by `uiMapID`. Zone names come from `C_Map.GetMapInfo(id).name` at runtime. Item names and icons come from `C_Item` at runtime.
- `/ea reset` must not touch `ns.db.learn`. `/ea reset guide` clears only `ns.db.learn`.
- Sleep mode: new game events go through `ns.On`, so `ns.SetEventsActive(false)` silences them.
- Version 1.2.0. Work on branch `dev/1.2.0-guide`, branched from `dev/1.1.0`.
- No "Co-Authored-By" lines in commits.
- New modules must be added to the `.toc`, to `MODULES` in `build.sh`, and to the `.toc`-rewrite `sed` regex in `build.sh` (otherwise the bundled install lists missing files).

## Review Focus

- A zone that has both static data and learned data: static values drive colour; learned summary appears only as an extra tooltip line. Pinned by `test_zonelist_static_wins`.
- A fresh character (rank nil before `SKILL_LINES_CHANGED`, or no Fishing skill at all): Guide header shows "Fishing not learned" and every row is uncoloured, no Lua error. Pinned by `test_classify_nil_skill`.
- A player in a micro-dungeon/sub-map (cave, inn interior): learning must record against the parent zone, not the sub-map. Pinned in Task 3's in-game check and `Stats.ZoneMapID` contract.
- Pruning learned items: a zone with more than 15 distinct non-junk items keeps the 15 most caught. Pinned by `test_recorditem_prunes_to_15`.
- "Fish got away" arriving when not fishing (e.g. another error with the same text, or an old event): ignored unless a cast is active or ended < 3 s ago. Pinned by Task 3 code contract and in-game check.

---

### Task 1: In-game probe (needs the user in game)

The spec requires three facts from the live client before data and learning are written. This task adds a permanent debug command and asks the user for output.

**Files:**
- Modify: `ExtremeAngler/Core.lua` (slash command block, ~line 356)
- Modify: `ExtremeAngler/Stats.lua` (append)

**Interfaces:**
- Produces: `Stats.ZoneMapID() -> number|nil` — the player's map walked up through parents while `mapType >= Enum.UIMapType.Dungeon` (4), so it returns a Zone (3), or the best map if no zone parent exists.

- [ ] **Step 1: Create branch** `git switch -c dev/1.2.0-guide` (from `dev/1.1.0`).
- [ ] **Step 2: Implement `Stats.ZoneMapID()`** in `Stats.lua` using `C_Map.GetBestMapForUnit("player")` and `C_Map.GetMapInfo(id).parentMapID`.
- [ ] **Step 3: Add `/ea where`** in `Core.lua`: prints best map ID, its `mapType`, `ZoneMapID()`, zone name, and the parent chain `id:type:name > ...`. Add it to the help list ("/ea where  - show map info (for bug reports)").
- [ ] **Step 4: Debug print for errors** in `Stats.lua`: `ns.On("UI_ERROR_MESSAGE", function(errType, msg) ... end)` printing `errType`, `msg`, and whether `msg == ERR_FISH_ESCAPED` / `ERR_FISH_NOT_HOOKED`, only when `ns.db.debug`.
- [ ] **Step 5: Build** `bash build.sh` → expect `ExtremeAngler: syntax OK, installed to ...`.
- [ ] **Step 6: Commit** `git commit -am "Add /ea where and debug output for fishing errors"`.
- [ ] **Step 7: Ask the user** (in Turkish) to: `/reload`, `/ea debug`, then `/ea where` in Elwynn Forest (or any vanilla zone), Riverglades, Shen'dralas, Zephras Isle, Mount Hyjal, Valanaar, one inside building/cave; and fish with a very low lure-less skill somewhere hard until a fish gets away, pasting the chat lines. **Stop until the output arrives.** Record the results in the plan file under "Probe results" (append section) and commit.

Decision rules from the probe:
- If vanilla map IDs are the Classic ones (Elwynn = 1429), use Classic uiMapIDs in Data.lua.
- If `ERR_FISH_ESCAPED` never matches but another message text appears for a lost fish, match that global string (or literal text) instead.
- If a new zone's `ZoneMapID()` is not type 3, the walk-up rule still holds; record whatever ID it returns.

---

### Task 2: Test harness, Data.lua, Logic.lua

**Files:**
- Modify: `.tools/package.json` (add `fengari` dependency), `.gitignore` unchanged
- Create: `.tools/test.js` — runs every `.tools/tests/*_test.lua` in fengari, after loading `ExtremeAngler/Data.lua` and `ExtremeAngler/Logic.lua` each as a chunk called with varargs `("ExtremeAngler", ns)` where `ns` is a shared table. Prints `ok <name>` / `FAIL <name>: <msg>` and exits 1 on any failure. Test files define global functions named `test_*`; the runner calls each.
- Create: `.tools/tests/logic_test.lua`
- Create: `ExtremeAngler/Data.lua`, `ExtremeAngler/Logic.lua`
- Modify: `ExtremeAngler/ExtremeAngler.toc` (add `Data.lua`, `Logic.lua` after `Core.lua`), `build.sh` (MODULES = `Core Data Logic Gear Stats UI Toast Click Guide Map Options`; sed regex lists all non-Core modules). `Guide`/`Map` files will exist from Tasks 4–5; until then create them as one-line stubs (`local ADDON, ns = ...`) so the build passes.

**Interfaces (Produces):**
- `ns.FishData.zones[uiMapID] = { min = n, clean = n, fish = { itemID, ... }, src = "wowhead"|"community", note = string|nil }`
- `ns.FishData.newZones = { uiMapID, ... }`
- `ns.FishData.poles[itemID] = bonus`, `ns.FishData.lures[itemID] = bonus`
- `Logic.Bucket(skill) -> number` (`floor(skill/25)*25`)
- `Logic.Record(learn, mapID, effSkill, kind)` — `kind` ∈ `"cast"|"catch"|"escape"`; creates `learn[mapID][bucket] = {c=0,k=0,e=0}` as needed and increments `c`/`k`/`e`.
- `Logic.RecordItem(learn, mapID, itemID, qty, quality)` — ignores `quality == 0`; adds to `learn[mapID].items[itemID]`; prunes to 15 by dropping the lowest count.
- `Logic.Learned(zoneLearn) -> { casts, catches, escapes, observedMin, observedClean, fewSamples } | nil` — nil when no casts. `observedMin` = lowest bucket with `k > 0`; `observedClean` = lowest bucket with `c >= 10` and `e == 0`; `fewSamples = casts < 20`. Numeric keys only (skip `items`).
- `Logic.Classify(E, min, clean) -> "red"|"yellow"|"green"|"gray"|nil` — nil if any argument is nil; red `E < min`; yellow `E < clean`; green `E < clean + 75`; else gray.
- `Logic.BestBonus(ownedIDs, bonusTable) -> number` — max bonus among owned IDs, 0 if none.
- `Logic.ZoneList(zones, newZones, learn) -> array of { mapID, min, clean, src, learned }` — union of all three sources, one row per mapID; `learned = Logic.Learned(learn[mapID])`. Sorted by `min` if present else `learned.observedMin`; rows with neither last; ties by mapID.
- `Logic.BestForYou(rows, E, n) -> array of rows` — rows with `min`/`clean` classified "green", sorted by `clean` descending, first `n`.
- `Logic.FishIndex(zones, learn) -> { [itemID] = { mapID, ... } }` — static `fish` lists plus `learn[*].items`, no duplicate mapIDs per item.

- [ ] **Step 1: Add fengari** `cd .tools && npm install fengari` → `package.json` lists it.
- [ ] **Step 2: Write failing tests** in `.tools/tests/logic_test.lua`, using a small `eq(a, b, msg)` helper:

```lua
function test_bucket() eq(Logic.Bucket(0),0); eq(Logic.Bucket(24),0); eq(Logic.Bucket(25),25); eq(Logic.Bucket(167),150) end
function test_record_counts()
  local L = {}
  Logic.Record(L, 1, 160, "cast"); Logic.Record(L, 1, 160, "cast"); Logic.Record(L, 1, 160, "escape"); Logic.Record(L, 1, 170, "catch")
  eq(L[1][150].c, 2); eq(L[1][150].e, 1); eq(L[1][150].k, 1)
end
function test_recorditem_skips_junk() local L = {}; Logic.RecordItem(L, 1, 999, 1, 0); eq(L[1] and L[1].items and L[1].items[999], nil) end
function test_recorditem_prunes_to_15()
  local L = {}
  for id = 1, 16 do Logic.RecordItem(L, 1, id, id, 1) end   -- item 1 has the lowest count
  local n = 0; for _ in pairs(L[1].items) do n = n + 1 end
  eq(n, 15); eq(L[1].items[1], nil); eq(L[1].items[16], 16)
end
function test_learned_values()
  local z = { [100] = { c = 12, k = 4, e = 6 }, [150] = { c = 10, k = 10, e = 0 }, [175] = { c = 3, k = 3, e = 0 }, items = {} }
  local r = Logic.Learned(z)
  eq(r.observedMin, 100); eq(r.observedClean, 150); eq(r.casts, 25); eq(r.fewSamples, false)
end
function test_learned_nil_when_empty() eq(Logic.Learned(nil), nil); eq(Logic.Learned({ items = {} }), nil) end
function test_classify()
  eq(Logic.Classify(100, 130, 205), "red"); eq(Logic.Classify(130, 130, 205), "yellow")
  eq(Logic.Classify(205, 130, 205), "green"); eq(Logic.Classify(279, 130, 205), "green"); eq(Logic.Classify(280, 130, 205), "gray")
end
function test_classify_nil_skill() eq(Logic.Classify(nil, 130, 205), nil); eq(Logic.Classify(150, nil, nil), nil) end
function test_bestbonus() eq(Logic.BestBonus({ 6256, 6367 }, { [6256] = 0, [6367] = 20 }), 20); eq(Logic.BestBonus({}, { [1] = 5 }), 0) end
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
  eq(#best, 2); eq(best[1].mapID, 3); eq(best[2].mapID, 2)    -- 1 is gray (160 >= 25+75), 4 is yellow
end
function test_fishindex()
  local idx = Logic.FishIndex({ [10] = { fish = { 6291 } } }, { [20] = { items = { [6291] = 3, [6308] = 1 } } })
  eq(#idx[6291], 2); eq(idx[6308][1], 20)
end
function test_data_sane()
  for id, z in pairs(ns.FishData.zones) do
    assert(type(id) == "number" and z.min and z.clean and z.min <= z.clean and #z.fish >= 1 and #z.fish <= 8, "zone " .. id)
    assert(z.src == "wowhead" or z.src == "community", "src " .. id)
  end
  for _, id in ipairs(ns.FishData.newZones) do assert(not ns.FishData.zones[id] or ns.FishData.zones[id].src == "community", "newZone " .. id) end
end
```

- [ ] **Step 3: Run** `node .tools/test.js` → expect FAILs (Logic undefined).
- [ ] **Step 4: Fill `Data.lua`.**
  - Vanilla zones: min/no-getaway skill values and common fish from Wowhead Classic zone pages (`classic.wowhead.com/zone=<id>`, "Fishing" tab) and the Classic fishing zone table on warcraft.wiki.gg ("Fishing" → zone requirements). Negative minimums become 1. Include the six capitals and every vanilla zone with fishable water; exclude instances. Fish lists: up to 8 most common fish/catchable items, no junk, no chests. Comment each row with the zone name.
  - `newZones`: the IDs found in Task 1. Riverglades additionally gets `src = "community", note = "Powderfuse Port: reported 210 skill + lure"` **only** as a `note`, without min/clean (put it in a separate `ns.FishData.notes[mapID]` string table, since min/clean are required in `zones`).
  - `poles`: 6256=0, 12225=3, 6365=5, 6366=15, 6367=20, 19022=25, 19970=35. `lures`: 6529=25, 6530=50, 6811=50, 6532=75, 7307=75, 6533=100.
- [ ] **Step 5: Implement `Logic.lua`** (no WoW API calls; `ns.Logic = Logic`).
- [ ] **Step 6: Run** `node .tools/test.js` → all `ok`, exit 0. Then `bash build.sh` → syntax OK.
- [ ] **Step 7: Commit** `git add -A .tools/package.json .tools/package-lock.json .tools/test.js .tools/tests ExtremeAngler build.sh && git commit -m "Fishing data, guide logic and Lua unit tests"`.

---

### Task 3: Learning in Stats.lua

**Files:**
- Modify: `ExtremeAngler/Core.lua` (`ns.defaults`: add `learn = {}`, `showMapSkill = true`; slash `reset guide`)
- Modify: `ExtremeAngler/Stats.lua`

**Interfaces:**
- Consumes: `Logic.Record`, `Logic.RecordItem`, `Stats.ZoneMapID`, `Stats.GetSkill`
- Produces: `Stats.EffectiveSkill() -> rank|nil, E|nil, poleBonus, lureBonus` where `E = rank + Logic.BestBonus(owned poles) + Logic.BestBonus(owned usable lures)`. Owned = equipped in slots 16/28 or in bags 0–5 (`GetItemCount(id) > 0`); lures must pass `IsUsableItem`. Fires `ns.Fire("LEARN")` after each record.

- [ ] **Step 1: Record** — on `FISH_START`: `Logic.Record(ns.db.learn, mapID, rank + modifier, "cast")` (live modifier from `Stats.GetSkill`, which is the real bonus at cast time). In the existing `CHAT_MSG_LOOT` handler, where a new cast is counted: `"catch"`; for every item: `Logic.RecordItem(..., quality)` (quality nil → treat as 1). On `UI_ERROR_MESSAGE` matching the escape string from Task 1, only if `ns.fishing` or `GetTime() - castStopTime < 3`: `"escape"`. Skip all recording when `ZoneMapID()` or rank is nil. Replace the Task 1 debug print with a debug-gated `"learn: <kind> map=<id> skill=<n>"`.
- [ ] **Step 2: `Stats.EffectiveSkill()`** as in Interfaces.
- [ ] **Step 3: Reset** — `/ea reset guide` sets `ns.db.learn = {}`, prints "Learned fishing guide data reset.", fires `LEARN`. Verify `Stats.Reset()` does not touch `learn`. Help line: "/ea reset guide  - forget learned zone data".
- [ ] **Step 4: Build** `bash build.sh` → syntax OK; `node .tools/test.js` still green.
- [ ] **Step 5: In-game check** (user): `/ea debug`, fish 3 casts → three `learn: cast` and matching `learn: catch` lines with the right map ID; inside a cave/building the map ID is the parent zone's.
- [ ] **Step 6: Commit** `git commit -am "Learn casts, catches, escapes and items per zone and skill"`.

---

### Task 4: Guide window

**Files:**
- Create: `ExtremeAngler/Guide.lua`
- Modify: `ExtremeAngler/UI.lua` (book icon in panel header), `ExtremeAngler/Bindings.xml`, `ExtremeAngler/Core.lua` (`/ea guide`)

**Interfaces:**
- Consumes: `Logic.ZoneList`, `Logic.Classify`, `Logic.BestForYou`, `Logic.FishIndex`, `Stats.EffectiveSkill`, `Stats.ZoneMapID`, `Stats.ItemInfo`, `ns.FishData`
- Produces: `ns.ToggleGuide()`; global `ExtremeAngler_ToggleGuide()` for the binding; constants `ns.CLASS_COLORS = { red = {1,.3,.3}, yellow = {1,.82,0}, green = {.3,1,.4}, gray = {.6,.6,.6}, learned = {.4,.7,1} }` (Map.lua reuses them).

- [ ] **Step 1: Window shell** — frame `ExtremeAnglerGuide` created on first `ns.ToggleGuide()`, ~460×420, same backdrop/accent/fonts as the stats panel (copy `SetFlatBackdrop`/accent pattern from `UI.lua`; if those helpers are local, expose them as `ns.UI.SetFlatBackdrop` etc. rather than duplicating), movable (position saved in `ns.db.guidePos`), added to `UISpecialFrames`, tabs "Zones" / "Fish", close button.
- [ ] **Step 2: Header** — "Your skill: <rank> · with your best pole + lure: <E>"; "Fishing not learned" if rank nil. Second line "Best for you now: A, B, C" (from `BestForYou(rows, E, 3)`), or "Best for you now: -" if none.
- [ ] **Step 3: Zones tab** — scrollable rows (FauxScrollFrame or `ScrollFrame` with recycled rows; ~60 rows max): coloured dot + zone name, Min, No escape, up to 4 fish icons. Colour from `Classify`; learned-only rows: `learned` colour, "?" in Min/No escape, text "caught at <observedMin>+[, no escapes at <observedClean>+] (your data)", "few samples" suffix when `fewSamples`; no-data rows: grey "No data yet" plus `FishData.notes[mapID]` if any. Current zone row highlighted. Row hover tooltip: zone name, source label ("Source: Wowhead (Classic)" / "Source: your data" / "Source: community report"), full fish list in quality colours, learned summary "Your data: <casts> casts, <escapes> escapes" when present. Fish icon hover: `GameTooltip:SetItemByID`. Uncached items: `Item:CreateFromItemID(id):ContinueOnItemLoad` then refresh the row.
- [ ] **Step 4: Fish tab** — search `EditBox` (case-insensitive substring on item name), list of all fish from `FishIndex`; clicking a fish shows its zones beneath with min/clean (or learned summary) in the same colours.
- [ ] **Step 5: Openers** — `/ea guide` (+ help line "/ea guide  - open the fishing guide"); book icon (`Interface\Icons\INV_Misc_Book_09`, tooltip "Fishing Guide") left of the lock button in the panel header; `Bindings.xml` adds `<Binding name="EXTREMEANGLER_GUIDE" category="ADDONS">ExtremeAngler_ToggleGuide()</Binding>` with `BINDING_NAME_EXTREMEANGLER_GUIDE = "Toggle Fishing Guide"`. Refresh the open window on `LEARN`, `SKILL_UP`, `BAG_UPDATE_DELAYED` (throttled 1 s) and `ZONE_CHANGED_NEW_AREA`.
- [ ] **Step 6: Build** `bash build.sh` → syntax OK; tests green.
- [ ] **Step 7: In-game check** (user): open via all three openers; colours match the rule at the character's skill; learned-only and no-data rows display as specified; Fish search finds "Raw Brilliant Smallfish"; ESC closes; window doesn't exist before first open (`/ea mem` before/after roughly unchanged at login).
- [ ] **Step 8: Commit** `git commit -am "Fishing Guide window"`.

---

### Task 5: World map line

**Files:**
- Create: `ExtremeAngler/Map.lua`

**Interfaces:**
- Consumes: `ns.FishData`, `Logic.Classify`, `Logic.Learned`, `Stats.EffectiveSkill`, `ns.CLASS_COLORS`
- Produces: `ns.Map.Refresh()`

- [ ] **Step 1: Label** — one `FontString` on a child frame of `WorldMapFrame.ScrollContainer`, bottom-left corner, created lazily on first `WorldMapFrame` `OnShow` (use `HookScript`, never replace scripts — taint).
- [ ] **Step 2: Content** — zone map (type 3): "Fishing <min> / <clean> · You: <E> (<state>)" with state text `too low`/`escapes likely`/`good`/`easy`; learned-only: "Fishing: your data - caught at <observedMin>+"; no data: hidden. Continent map (type 2): an `OnUpdate` on the label's frame, throttled to 0.1 s and only while the map is shown and the mouse is over the scroll container, gets the zone under the cursor via `ScrollContainer:GetNormalizedCursorPosition()` + `C_Map.GetMapInfoAtPosition(mapID, x, y)` and shows "<zone>: Fishing <min> / <clean>" in the same format. Hook map changes with `hooksecurefunc(WorldMapFrame, "OnMapChanged", ns.Map.Refresh)`.
- [ ] **Step 3: Option** — `ns.db.showMapSkill` false → label hidden and `OnUpdate` cleared.
- [ ] **Step 4: Build** `bash build.sh`; tests green.
- [ ] **Step 5: In-game check** (user): line correct in own zone and another zone; continent hover updates; toggling the option hides it; no "action blocked" / taint errors when opening the map in combat.
- [ ] **Step 6: Commit** `git commit -am "Fishing skill line on the world map"`.

---

### Task 6: Options, docs, version

**Files:**
- Modify: `ExtremeAngler/Options.lua`, `ExtremeAngler/ExtremeAngler.toc` (`## Version: 1.2.0`), `ExtremeAngler/CHANGELOG.md`, `ExtremeAngler/README.md`, root `README.md` if it lists features

- [ ] **Step 1: Options** — checkbox "Show fishing skill on the world map" (`showMapSkill`, tooltip "Adds a line to the world map with the fishing skill each zone needs.") and button "Open Fishing Guide". Use the existing `Check`/`Opt` helpers; keep the panel layout from fitting (check the panel height).
- [ ] **Step 2: CHANGELOG** — new section above 1.1.0:

```
## Unreleased (1.2.0)

- Fishing Guide (/ea guide, the book icon on the stats card, or a key in Keybindings): every zone's fishing skill range and its fish, coloured for your skill, with the best zones for you right now.
- Fish search: find which zones a fish comes from.
- The world map shows the fishing skill a zone needs; hover zones on the continent map.
- New zones without public data learn from your own catches and show "your data" until there's more.
- /ea reset guide forgets learned zone data; /ea reset no longer touches it.
```

- [ ] **Step 3: README** — add a "Fishing Guide" feature section right after Smart Cast, and the new slash commands.
- [ ] **Step 4: Final checks** — `node .tools/test.js` green; `bash build.sh` OK; `bash build.sh package` creates `dist/ExtremeAngler-1.2.0.zip` containing `Data.lua Logic.lua Guide.lua Map.lua`.
- [ ] **Step 5: Commit** `git commit -am "1.2.0: options, changelog, readme"`.
