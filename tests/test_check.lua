local ns = {}
ns.CATALOG = {
  { name = "Flasks", items = { { id = 13510, name = "Flask of the Titans", qty = 1 } } },
  { name = "Potions", items = {
    { id = 13446, name = "Major Healing Potion", qty = 10 },
    { id = 13444, name = "Major Mana Potion", qty = 10 },
  } },
}
assert(loadfile("Lists.lua"))("RaidHelper", ns)
assert(loadfile("Check.lua"))("RaidHelper", ns)
local L = ns.Lists
L:Bind({}, "Fakecrits - Firemaw")
local list = L:Active()
L:Add(list, 13510, 2)  -- flask: have 0, 1 in the bank
L:Add(list, 13446, 10) -- healing: have 12
L:Add(list, 12404, 5)  -- stones (not in the catalog): have 3
F.world.bags = { [13446] = 12, [12404] = 3 }
F.world.bank = { [13510] = 1, [12404] = 20 }
F.world.names = { [13446] = "Major Healing Potion", [12404] = "Dense Sharpening Stone" }

local rows, missing, total = ns.CheckList(list)
check("total items", total, 3)
check("missing items", missing, 2)
check("missing first, in list order", rows[1].id .. "," .. rows[2].id .. "," .. rows[3].id, "13510,12404,13446")
check("have", rows[1].have, 0)
check("need", rows[1].need, 2)
check("bank count", rows[1].bank, 1)
check("not enough", rows[1].ok, false)
check("enough", rows[3].ok, true)
check("more than needed is fine", rows[3].have, 12)
check("client name used", rows[2].name, "Dense Sharpening Stone")
check("catalog name while the client hasn't loaded it", rows[1].name, "Flask of the Titans")
check("uncached item requested", F.world.requested[13510], true)
check("icon", rows[1].icon, 1013510)

F.world.bags[13510], F.world.bags[12404] = 2, 5
rows, missing = ns.CheckList(list)
check("all set", missing, 0)
check("summary all set", ns.Summary(0, 3), "All set")
check("summary missing", ns.Summary(2, 3), "2 missing")
check("summary empty", ns.Summary(0, 0), "Empty list")
check("unknown item name", ns.ItemName(1), "Item 1")

-- the catalog: by id, and search with category headers
check("catalog lookup", ns.CatalogItem(13444).name, "Major Mana Potion")
check("catalog category", ns.CatalogItem(13444).category, "Potions")
check("not in the catalog", ns.CatalogItem(12404), nil)
local all = ns.SearchCatalog("")
check("everything: 2 headers + 3 items", #all, 5)
check("header first", all[1].header, "Flasks")
check("then its item", all[2].item.id, 13510)
local hits = ns.SearchCatalog("mana")
check("search is case-insensitive", #hits, 2)
check("search keeps the header", hits[1].header, "Potions")
check("search hit", hits[2].item.name, "Major Mana Potion")
check("search by category name", #ns.SearchCatalog("flask"), 2)
check("no hits", #ns.SearchCatalog("zzz"), 0)
check("magic characters are plain text", #ns.SearchCatalog("(%"), 0)

-- variants that count as one item (talent-improved Major Healthstones count as the plain one)
ns.SAME_ITEM = { [19012] = 9421, [19013] = 9421 }
check("variant maps to the plain item", ns.Canonical(19013), 9421)
check("plain item maps to itself", ns.Canonical(9421), 9421)
local hs = L:Create("HS")
L:Add(hs, 9421, 2)
F.world.bags[19013] = 1
F.world.bags[9421] = 1
F.world.bank[19012] = 3
rows = ns.CheckList(hs)
check("variants counted together", rows[1].have, 2)
check("variants counted in the bank too", rows[1].bank, 3)
check("enough with variants", rows[1].ok, true)

-- the check view groups rows by catalog category, in catalog order, with a header for each
local g = L:Create("Grouped")
L:Add(g, 12404, 5)  -- not in the catalog
L:Add(g, 13446, 10) -- Potions
L:Add(g, 13510, 2)  -- Flasks
L:Add(g, 13444, 10) -- Potions
F.world.bags = { [13446] = 10 }
local shown = ns.GroupByCategory((ns.CheckList(g)))
local parts = {}
for _, e in ipairs(shown) do parts[#parts + 1] = e.header or tostring(e.id) end
check("grouped in catalog order, Other last, missing first inside a group", table.concat(parts, ","),
  "Flasks,13510,Potions,13444,13446,Other,12404")
check("nothing on the list, nothing shown", #ns.GroupByCategory({}), 0)
