-- world buffs: on the list like items; present when active on you or stored in a Chronoboon Displacer
local ns = F.load("Catalog.lua", "Lists.lua", "Check.lua")
local L = ns.Lists
L:Bind({}, "Fakecrits - Firemaw")
local list = L:Active()

local all = ns.SearchCatalog("")
check("world buffs come first in the catalog", all[1].header, "World buffs")
check("first world buff", all[2].item.id, "buff:ony")
check("world buffs found by search", ns.SearchCatalog("zandalar")[2].item.id, "buff:zg")
check("world buff catalog entry", ns.CatalogItem("buff:ony").category, "World buffs")
check("world buff amount is 1", ns.CatalogItem("buff:zg").qty, 1)
check("a buff id", ns.IsBuff("buff:ony"), true)
check("an item id", ns.IsBuff(13510), false)
check("unknown buff id", ns.IsBuff("buff:nope"), false)

for _, key in ipairs({ "ony", "zg", "dmf_damage", "songflower", "rend" }) do L:Add(list, "buff:" .. key, 1) end
local rows, missing, total = ns.CheckList(list)
local function rowOf(id) for _, r in ipairs(rows) do if r.id == id then return r end end end
check("no world buffs: all missing", missing, 5)
check("counted with the items", total, 5)
check("buff rows flagged", rowOf("buff:ony").buff, true)
check("missing buff: no state", rowOf("buff:ony").state, nil)
check("missing buff needs 1", rowOf("buff:ony").need, 1)

-- active on you (either spell ID; Blizzard changed them in 2021)
F.world.auras[355363] = {}
F.world.auras[15366] = {}
rows, missing = ns.CheckList(list)
check("active buff", rowOf("buff:ony").state, "active")
check("active buff is enough", rowOf("buff:ony").ok, true)
check("old spell ID counts too", rowOf("buff:songflower").state, "active")
check("two present, three missing", missing, 3)

-- stored in a Chronoboon: the Supercharged Chronoboon Displacer aura keeps the remaining times
-- (points 7 = Spirit of Zandalar, 9/10 = Sayge's Fortune time and spell)
F.world.auras[349981] = { points = { 0, 0, 0, 0, 0, 0, 5400, 0, 3000, 23768, 0, 0, 0 } }
rows, missing = ns.CheckList(list)
check("booned Spirit of Zandalar", rowOf("buff:zg").state, "booned")
check("booned Sayge's Dark Fortune of Damage", rowOf("buff:dmf_damage").state, "booned")
check("another fortune is not", ns.BuffState("buff:dmf_agility"), nil)
check("not stored, not active", rowOf("buff:rend").state, nil)
check("active wins over booned", ns.BuffState("buff:songflower"), "active")
check("one missing", missing, 1)

-- if the stored values move by a place, the Sayge spell ID shows where they went
F.world.auras[349981] = { points = { 0, 0, 0, 0, 0, 0, 0, 5400, 0, 3000, 23768, 0, 0 } }
check("moved layout: Zandalar still found", ns.BuffState("buff:zg"), "booned")
check("moved layout: fortune still found", ns.BuffState("buff:dmf_damage"), "booned")
F.world.auras[349981] = { points = { 0, 0, 0, 0, 0, 3600, 0, 0, 0, 0, 0, 0, 0 } }
check("no fortune stored: default layout (6 = Warchief's Blessing)", ns.BuffState("buff:rend"), "booned")
F.world.auras[349981] = nil
check("no Chronoboon: not booned", ns.BuffState("buff:rend"), nil)

-- names and icons come from the client (any language), English until it knows the spell
F.world.spellNames[24425] = "Geist von Zandalar"
check("client name", ns.ItemName("buff:zg"), "Geist von Zandalar")
check("English fallback", ns.ItemName("buff:ony"), "Rallying Cry of the Dragonslayer")
check("spell icon", ns.ItemIcon("buff:zg"), 2024425)
check("Canonical leaves buffs alone", ns.Canonical("buff:zg"), "buff:zg")
