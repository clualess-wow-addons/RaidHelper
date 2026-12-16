-- the built-in catalog and the toc: every item once, sane amounts, every Lua file loaded in order
local ns = F.load("Catalog.lua", "Gear.lua", "GearNature.lua", "Raids.lua")
local seen, count, bad = {}, 0, {}
local cats = { ns.KEY_ITEMS }
for _, c in ipairs(ns.CATALOG) do cats[#cats + 1] = c end
for _, c in ipairs(ns.GEAR_NATURE) do cats[#cats + 1] = c end
for _, c in ipairs(ns.GEAR) do cats[#cats + 1] = c end
for _, cat in ipairs(cats) do
  check("category has a name: " .. tostring(cat.name), type(cat.name) == "string" and cat.name ~= "", true)
  for _, it in ipairs(cat.items) do
    count = count + 1
    if seen[it.id] then bad[#bad + 1] = "duplicate " .. it.id end
    seen[it.id] = true
    if type(it.name) ~= "string" or it.name == "" then bad[#bad + 1] = "no name " .. it.id end
    if type(it.qty) ~= "number" or it.qty < 1 or it.qty > 999 or it.qty % 1 ~= 0 then bad[#bad + 1] = "qty " .. it.id end
  end
end
check("catalog has items", count > 100, true)
check("catalog entries valid", table.concat(bad, "; "), "")
for variant, plain in pairs(ns.SAME_ITEM) do
  check("variant " .. variant .. " points at a catalog item", seen[plain], true)
  check("variant " .. variant .. " not listed itself", seen[variant], nil)
end
check("seven raids", #ns.RAIDS, 7)
check("raid name lookup", ns.RaidName(531), "Temple of Ahn'Qiraj")

local toc, files = io.open("RaidPrep.toc"):read("a"), {}
for line in toc:gmatch("[^\r\n]+") do
  if not line:match("^##") and line:match("%S") then files[#files + 1] = (line:gsub("\\", "/")) end
end
check("toc loads Core last", files[#files], "Core.lua")
local missing = {}
for _, f in ipairs(files) do if not io.open(f) then missing[#missing + 1] = f end end
check("every toc file exists", table.concat(missing, ","), "")
local listed = {}
for _, f in ipairs(files) do listed[f] = true end
local p = io.popen("find . -name '*.lua' -not -path './tests/*' | sed 's#^./##'")
local unlisted = {}
for f in p:lines() do if not listed[f] then unlisted[#unlisted + 1] = f end end
p:close()
check("every addon file is in the toc", table.concat(unlisted, ","), "")

-- world buffs: unique keys and spells, one stored-time place each (fortunes share theirs)
local keys, spells, places, wbBad = {}, {}, {}, {}
for _, b in ipairs(ns.WORLD_BUFFS) do
  if keys[b.key] then wbBad[#wbBad + 1] = "key " .. b.key end
  keys[b.key] = true
  if #b.spells == 0 then wbBad[#wbBad + 1] = "no spell " .. b.key end
  for _, s in ipairs(b.spells) do
    if spells[s] then wbBad[#wbBad + 1] = "spell " .. s end
    spells[s] = true
  end
  if b.fortune then
    if b.boon then wbBad[#wbBad + 1] = "fortune with a place " .. b.key end
  else
    if type(b.boon) ~= "number" or places[b.boon] or b.boon == ns.BOON_FORTUNE_TIME or b.boon == ns.BOON_FORTUNE_SPELL then
      wbBad[#wbBad + 1] = "place " .. b.key
    end
    places[b.boon or 0] = true
  end
end
check("world buffs valid", table.concat(wbBad, "; "), "")
check("15 world buffs", #ns.WORLD_BUFFS, 15)

check("key items include the Onyxia cloak and the Drakefire Amulet", seen[15138] == true and seen[16309] == true, true)
check("frost resistance for every armor type plus any class", #ns.GEAR, 5)
check("nature resistance for every armor type plus any class", #ns.GEAR_NATURE, 5)

-- resistance gear: level 50 and up only (level = the item's required level, when it has one)
local low, withLevel = {}, 0
for _, group in ipairs({ ns.GEAR_NATURE, ns.GEAR }) do
  for _, cat in ipairs(group) do
    for _, it in ipairs(cat.items) do
      if it.level then
        withLevel = withLevel + 1
        if it.level < 50 then low[#low + 1] = it.name end
      end
    end
  end
end
check("resistance gear records required levels", withLevel > 70, true)
check("no resistance gear below level 50", table.concat(low, ", "), "")
local viscidus = { 5756, 10761, 7730, 10572, 9489 } -- Sliverblade, Coldrage Dagger, Cobalt Crusher, Freezing Shard, Gyromatic Icemaker
local missingFrost = {}
for _, id in ipairs(viscidus) do if not seen[id] then missingFrost[#missingFrost + 1] = id end end
check("Viscidus frost weapons and wands in key items", table.concat(missingFrost, ","), "")
local sand
for _, it in ipairs(ns.KEY_ITEMS.items) do if it.id == 19183 then sand = it end end
check("Hourglass Sand in key items", sand and sand.name, "Hourglass Sand")
check("Hourglass Sand suggests 5", sand and sand.qty, 5)
