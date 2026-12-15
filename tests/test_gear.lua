-- gear: key items right after world buffs, frost resistance at the end; worn gear counts as carried
local ns = {}
ns.CATALOG = { { name = "Flasks", items = { { id = 13510, name = "Flask of the Titans", qty = 1 } } } }
ns.KEY_ITEMS = { name = "Key items", items = { { id = 15138, name = "Onyxia Scale Cloak", qty = 1 } } }
ns.GEAR_NATURE = { { name = "Nature resistance: leather", items = { { id = 20295, name = "Blue Dragonscale Leggings", qty = 1 } } } }
ns.GEAR = { { name = "Frost resistance: plate", items = { { id = 22699, name = "Icebane Breastplate", qty = 1 } } } }
assert(loadfile("Lists.lua"))("RaidHelper", ns)
assert(loadfile("Check.lua"))("RaidHelper", ns)
local all = ns.SearchCatalog("")
local headers = {}
for _, e in ipairs(all) do if e.header then headers[#headers + 1] = e.header end end
check("order: key items, consumables, nature then frost resistance", table.concat(headers, ","),
  "Key items,Flasks,Nature resistance: leather,Frost resistance: plate")
check("gear found by search", ns.SearchCatalog("icebane")[2].item.id, 22699)
check("search by group name", #ns.SearchCatalog("frost resistance"), 2)
check("gear in the catalog index", ns.CatalogItem(15138).category, "Key items")

local L = ns.Lists
L:Bind({}, "Fakecrits - Firemaw")
local list = L:Active()
L:Add(list, 15138, 1)
L:Add(list, 22699, 1)
F.world.equipped = { [15138] = true }
local rows, missing = ns.CheckList(list)
local function rowOf(id) for _, r in ipairs(rows) do if r.id == id then return r end end end
check("worn gear counts", rowOf(15138).have, 1)
check("worn gear is enough", rowOf(15138).ok, true)
check("worn flag", rowOf(15138).equipped, true)
check("gear not worn or carried is missing", missing, 1)
F.world.bags = { [22699] = 1 }
rows, missing = ns.CheckList(list)
check("gear in bags counts", rowOf(22699).have, 1)
check("not worn", rowOf(22699).equipped, false)
check("all set", missing, 0)

-- a group entry: any of several items counts, under the entry's own name
ns2 = {}
ns2.CATALOG = {}
ns2.KEY_ITEMS = { name = "Key items", items = {
  { id = 21218, name = "Qiraji Resonating Crystal (any color)", qty = 1, group = true },
} }
ns2.SAME_ITEM = { [21321] = 21218, [21176] = 21218 }
assert(loadfile("Lists.lua"))("RaidHelper", ns2)
assert(loadfile("Check.lua"))("RaidHelper", ns2)
ns2.Lists:Bind({}, "Fakecrits - Firemaw")
local l2 = ns2.Lists:Active()
ns2.Lists:Add(l2, 21218, 1)
F.world.names[21218] = "Blue Qiraji Resonating Crystal"
F.world.bags = { [21321] = 1 }
F.world.equipped = {}
local r2 = ns2.CheckList(l2)
check("group: a red crystal counts", r2[1].have, 1)
check("group: enough", r2[1].ok, true)
check("group: shown under its own name", r2[1].name, "Qiraji Resonating Crystal (any color)")
check("group: dragging a black crystal adds the group", ns2.Canonical(21176), 21218)
