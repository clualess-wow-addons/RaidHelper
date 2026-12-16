local ns = F.load("Catalog.lua", "Gear.lua", "GearNature.lua", "Raids.lua", "Lists.lua", "Check.lua", "Bank.lua", "UI/Style.lua", "UI/Dropdown.lua", "UI/CheckView.lua",
  "UI/EditView.lua", "UI/Window.lua", "UI/Menu.lua", "Core.lua")
local core = RaidHelperCoreFrame
local function event(e, ...) F.run(core, "OnEvent", e, ...) end
local function last() return F.printed[#F.printed] or "" end
local W, L = ns.Window, ns.Lists

-- loading: an other character's list already saved
RaidHelperDB = { chars = { ["Fullbis - Firemaw"] = {
  lists = { { name = "Rogue", items = { { id = 8928, qty = 20 } }, raids = {} } }, active = "Rogue" } } }
event("ADDON_LOADED", "RaidHelper")
event("PLAYER_LOGIN")
check("bound to this character", L:CharKey(), "Fakecrits - Firemaw")
check("/rh registered", SLASH_RAIDHELPER1, "/rh")
check("bag changes watched", core:IsEventRegistered("BAG_UPDATE_DELAYED"), true)

-- /rh with an empty list
SlashCmdList.RAIDHELPER("")
check("/rh opens the window", W:IsShown(), true)
check("in the check view", W.mode, "check")
local f = RaidHelperWindow
-- opens the list picker fresh (as a player would after the last menu closed) and returns its description
local function openMenu()
  ns.UI.CloseMenu()
  F.run(f.header.list, "OnClick")
  return ns.UI.menuRoot
end
check("Escape closes it", UISpecialFrames[1], "RaidHelperWindow")
check("empty list summary", f.check.summary:GetText(), "Empty list")
check("empty hint shown", f.check.empty:IsShown(), true)
check("header shows the active list", f.header.list.label:GetText(), "Default")
SlashCmdList.RAIDHELPER("")
check("/rh again closes it", W:IsShown(), false)

-- edit view: add from the catalog by clicking
SlashCmdList.RAIDHELPER("edit")
check("/rh edit opens the edit view", W.mode, "edit")
check("mode button says Done", f.header.mode.label:GetText(), "Done")
check("check view hidden", f.check:IsShown(), false)
local cat, rows = f.edit.catalog, f.edit.list.rows
check("catalog starts with world buffs", cat.rows[1].header:GetText(), "WORLD BUFFS")
check("category rows have no icon", cat.rows[1].icon:IsShown(), false)
f.edit.search:SetText("flask")
F.run(f.edit.search, "OnTextChanged")
check("searching for flasks", cat.rows[1].header:GetText(), "FLASKS")
F.run(cat.rows[2], "OnClick")
local list = L:Active()
check("clicked item added", list.items[1].id, 13510)
check("with its suggested amount", list.items[1].qty, 1)
check("catalog row now says on list", cat.rows[2].right:GetText(), "on list")
check("catalog suggests amounts", cat.rows[3].right:GetText(), "+ 1")
check("your list shows it", rows[1].name:GetText(), "Flask of the Titans")
check("list title counts items", f.edit.listTitle:GetText(), "YOUR LIST  1 item")
F.run(cat.rows[1], "OnClick")
check("clicking a category adds nothing", #list.items, 1)
F.run(cat.rows[2], "OnClick")
check("clicking it again adds nothing", #list.items, 1)

-- amounts: plus, minus, shift for 5, typing
F.run(rows[1].plus, "OnClick")
check("plus", list.items[1].qty, 2)
F.world.shift = true
F.run(rows[1].plus, "OnClick")
check("shift-plus adds 5", list.items[1].qty, 7)
F.world.shift = false
F.run(rows[1].minus, "OnClick")
check("minus", list.items[1].qty, 6)
for _ = 1, 10 do F.run(rows[1].minus, "OnClick") end
check("minus stops at 1", list.items[1].qty, 1)
rows[1].qty:SetFocus()
rows[1].qty:SetText("12")
F.run(rows[1].qty, "OnEnterPressed")
check("typed amount", list.items[1].qty, 12)
check("box shows it", rows[1].qty:GetText(), "12")
rows[1].qty:SetFocus()
rows[1].qty:SetText("30")
F.run(rows[1].qty, "OnEscapePressed")
check("Escape keeps the old amount", list.items[1].qty, 12)
check("Escape restores the box", rows[1].qty:GetText(), "12")

-- search
f.edit.search:SetText("mana pot")
F.run(f.edit.search, "OnTextChanged")
check("search: category first", cat.rows[1].header:GetText(), "POTIONS")
local allMana = true
for i = 2, 4 do if not cat.rows[i].name:GetText():find("Mana Potion", 1, true) then allMana = false end end
check("search: only matching items", allMana, true)
check("search: rest hidden", cat.rows[5] == nil or not cat.rows[5]:IsShown(), true)
check("search hint hidden while typing", f.edit.search.hint:IsShown(), false)
f.edit.search:SetText("")
F.run(f.edit.search, "OnTextChanged")

-- dragging items from your bags
F.world.cursor = { "item", 19013 } -- an improved Major Healthstone
F.run(f.edit.drop, "OnReceiveDrag")
check("dropped item added as the plain healthstone", list.items[2].id, 9421)
check("cursor cleared", F.world.cursor, nil)
F.world.cursor = { "item", 12345 }
F.run(f.edit.left, "OnMouseUp")
check("clicking the list side with an item adds it", list.items[3].id, 12345)
check("item not in the catalog: amount 1", list.items[3].qty, 1)
F.world.cursor = { "item", 12345 }
F.run(rows[1], "OnReceiveDrag")
check("already on the list: not added twice", #list.items, 3)
check("and it tells you", last():find("already on your list", 1, true) ~= nil, true)
F.world.cursor = { "spell", 100 }
F.run(f.edit.drop, "OnReceiveDrag")
check("spells ignored", #list.items, 3)
F.run(rows[3].remove, "OnClick")
check("remove", #list.items, 2)

-- check view: what's missing, with bank counts; bag changes redraw it
F.world.bags = { [13510] = 3 }
F.world.bank = { [13510] = 4 }
F.run(f.header.mode, "OnClick")
check("Done goes back to the check view", W.mode, "check")
local cv = f.check
check("summary", cv.summary:GetText(), "2 missing")
check("summary in red", (cv.summary:GetTextColor()), 1)
check("grouped: category header first", cv.list.rows[1].header:GetText(), "FLASKS")
check("header rows have no icon", cv.list.rows[1].icon:IsShown(), false)
check("missing row", cv.list.rows[2].count:GetText(), "3/12")
check("bank hint", cv.list.rows[2].bank:GetText(), "+4 in bank")
check("count in red", (cv.list.rows[2].count:GetTextColor()), 1)
check("second group header", cv.list.rows[3].header:GetText(), "RUNES AND HEALTHSTONES")
check("no empty hint", cv.empty:IsShown(), false)
local small = select(2, f:GetSize())
F.world.bags = { [13510] = 12, [9421] = 1 }
event("BAG_UPDATE_DELAYED")
event("GET_ITEM_INFO_RECEIVED", 13510)
check("redraw waits a moment", #F.timers, 1)
F.flush()
check("bag change refreshes", cv.summary:GetText(), "All set")
check("all set in green", (cv.summary:GetTextColor()), 0.4)
check("enough: no bank hint", cv.list.rows[2].bank:GetText(), "")
check("window keeps its size for 2 rows", select(2, f:GetSize()), small)
for i = 1, 20 do L:Add(list, 50000 + i, 1) end
W:Refresh()
check("long list: 14 rows, then scrolls", #cv.list.data, 25)
check("items outside the catalog go under Other", cv.list.data[5].header, "Other")
check("long list: window grew", select(2, f:GetSize()) > small, true)
F.run(cv.list, "OnMouseWheel", -1)
check("wheel scrolls", cv.list.offset, 1)
for i = 1, 20 do L:Remove(list, 50000 + i) end
W:Refresh()

-- the list menu: new list (with a name check), raids, copy from another character, rename, delete
openMenu()
check("menu lists your lists", F.findMenu(ns.UI.menuRoot, "Default").kind, "Radio")
F.findMenu(ns.UI.menuRoot, "New list").a()
check("asks for a name", f.prompt:IsShown(), true)
f.prompt.input:SetText("default")
F.run(f.prompt.ok, "OnClick")
check("taken name: still asking", f.prompt:IsShown(), true)
check("taken name: says why", f.prompt.error:GetText(), "A list with that name already exists.")
f.prompt.input:SetText("MC")
F.run(f.prompt.input, "OnEnterPressed")
check("new list made and active", L:Active().name, "MC")
check("prompt closed", f.prompt:IsShown(), false)
check("header shows it", f.header.list.label:GetText(), "MC")
L:Add(L:Active(), 13446, 10)

openMenu()
F.findMenu(ns.UI.menuRoot, "Molten Core").b()
check("MC linked to Molten Core", L:ForRaid(409).name, "MC")
openMenu()
check("raid checkbox shows it", F.findMenu(ns.UI.menuRoot, "Molten Core").a(), true)

F.findMenu(ns.UI.menuRoot, "Rogue").a()
check("copy from Fullbis asks for a name", f.prompt.title:GetText(), "Copy \"Rogue\" from Fullbis as:")
check("suggests the same name", f.prompt.input:GetText(), "Rogue")
F.run(f.prompt.ok, "OnClick")
check("copied and active", L:Active().name, "Rogue")
check("copied items", L:Active().items[1].id, 8928)

openMenu()
F.findMenu(ns.UI.menuRoot, "Rename list").a()
f.prompt.input:SetText("Poisons")
F.run(f.prompt.ok, "OnClick")
check("renamed", L:Active().name, "Poisons")
openMenu()
F.findMenu(ns.UI.menuRoot, "Delete list").a()
check("delete asks without a name box", f.prompt.input:IsShown(), false)
F.run(f.prompt.ok, "OnClick")
check("deleted", L:Get("Poisons"), nil)
openMenu()
F.findMenu(ns.UI.menuRoot, "Default").b()
check("menu switches lists", L:Active().name, "Default")

-- entering Molten Core: switches to its list and reminds you of what's short
F.world.instanceID, F.world.instanceType = 409, "raid"
event("ZONE_CHANGED_NEW_AREA")
check("switched to the MC list", L:Active().name, "MC")
check("says so", last(), "|cff66ccffRaid Helper|r: using your MC list in Molten Core.")
F.flush()
check("reminder", last(), "|cff66ccffRaid Helper|r: 1 missing on your MC list. Type /rh to see what.")
local n = #F.printed
event("PLAYER_ENTERING_WORLD")
F.flush()
check("same zone again: no repeat", #F.printed, n)

-- other commands
SlashCmdList.RAIDHELPER("list default")
check("/rh list switches", L:Active().name, "Default")
SlashCmdList.RAIDHELPER("list nope")
check("/rh list unknown", last(), "|cff66ccffRaid Helper|r: no list named \"nope\".")
SlashCmdList.RAIDHELPER("help")
check("/rh help", last(), "|cff66ccffRaid Helper|r: /rh reset: put the window back in the middle")

-- window position: kept by the top-left corner after a drag, reset puts it back
f.GetLeft = function() return 400 end
f.GetTop = function() return 700 end
F.run(f.header, "OnDragStop")
check("position saved by top-left", table.concat(ns.db.position, ","), "TOPLEFT,BOTTOMLEFT,400,700")
SlashCmdList.RAIDHELPER("reset")
check("reset forgets it", ns.db.position, nil)
check("back in the middle", select(3, f:GetPoint()), "CENTER")
check("close button", (function() F.run(f.header.close, "OnClick") return W:IsShown() end)(), false)

-- ===== review fixes =====
SlashCmdList.RAIDHELPER("edit")
L:SetActive("Default")
list = L:Active()
for i = 1, 20 do L:Add(list, 60000 + i, 2) end
W:Refresh()
rows = f.edit.list.rows
local box = rows[1].qty
local firstID = rows[1].itemID

-- typing selects the old amount, so a new number replaces it
box:SetFocus()
check("focus selects the amount", rawget(box, "_highlighted"), true)

-- a box with focus stays with its item when the rows move (scroll, list switch)
box:SetText("33")
F.run(f.edit.list, "OnMouseWheel", -1)
check("scroll: typed amount kept for its own item", L:Qty(list, firstID), 33)
check("scroll: the row's new item untouched", L:Qty(list, rows[1].itemID), list.items[2].qty)
check("scroll: box lets go of focus", box:HasFocus(), false)
check("scroll: box shows the new item's amount", box:GetText(), tostring(list.items[2].qty))
F.run(f.edit.list, "OnMouseWheel", 1)

-- removing a row while its box has focus really removes it
local row3 = rows[3]
local id3 = row3.itemID
row3.qty:SetFocus()
row3.qty:SetText("9")
F.run(row3.remove, "OnClick")
check("remove with focus: gone", L:Qty(list, id3), 0)

-- +/- on the focused row act on the latest amount
local row2 = rows[2]
row2.qty:SetFocus()
row2.qty:SetText("7")
F.run(row2.plus, "OnClick")
check("plus after typing: typed amount + 1", L:Qty(list, row2.itemID), 8)

-- an empty box is a cancel, not a delete; 0 means 1
local id1 = rows[1].itemID
local before = L:Qty(list, id1)
rows[1].qty:SetFocus()
rows[1].qty:SetText("")
F.run(rows[1].qty, "OnEnterPressed")
check("empty box: item kept", L:Qty(list, id1), before)
check("empty box: old amount shown again", rows[1].qty:GetText(), tostring(before))
rows[1].qty:SetFocus()
rows[1].qty:SetText("0")
F.run(rows[1].qty, "OnEnterPressed")
check("0 typed: amount 1, item kept", L:Qty(list, id1), 1)
rows[1].qty:SetFocus()
rows[1].qty:SetText("15")
f.edit.search:SetFocus()
check("clicking elsewhere commits the amount", L:Qty(list, id1), 15)
f.edit.search:ClearFocus()

-- the whole window takes dropped items (no click-through to the world, no destroy-item prompt)
F.world.cursor = { "item", 70001 }
F.run(f, "OnReceiveDrag")
check("drop anywhere on the window adds it", L:Qty(list, 70001), 1)
F.world.cursor = { "item", 70002 }
F.run(f, "OnMouseUp")
check("click-place anywhere on the window adds it", L:Qty(list, 70002), 1)
check("cursor emptied", F.world.cursor, nil)

-- a yes/no prompt takes keyboard focus away from hidden boxes
f.edit.search:SetFocus()
openMenu()
F.findMenu(ns.UI.menuRoot, "Delete list").a()
check("yes/no prompt: no box keeps focus", GetCurrentKeyBoardFocus(), nil)
F.run(f.prompt.cancel, "OnClick")

-- copy suggestions stay within the name limit and free
local long = L:Create(string.rep("a", 38))
openMenu()
F.findMenu(ns.UI.menuRoot, "Copy a list").children[#L:All()].a()
local suggestion = f.prompt.input:GetText()
check("long copy name: fits", #suggestion <= 40, true)
check("long copy name: free", L:Get(suggestion), nil)
F.run(f.prompt.ok, "OnClick")
check("long copy made", L:Active().name, suggestion)
L:Delete(L:Active())
L:Delete(long)

-- menu actions use the list that is active when you click, not when the menu opened
L:SetActive("Default")
openMenu()
local renameItem = F.findMenu(ns.UI.menuRoot, "Rename list")
L:SetActive("MC")
renameItem.a()
check("rename asks about the current list", f.prompt.title:GetText(), "Rename \"MC\" to:")
F.run(f.prompt.cancel, "OnClick")

-- picking a list by clicking its dropdown row
openMenu()
local mcRow
for _, r in ipairs(ns.UI.menuPanels[1].rows) do if r:IsShown() and r.text:GetText() == "MC" then mcRow = r end end
L:SetActive("Default")
F.run(mcRow, "OnClick")
check("clicking a list row switches to it", L:Active().name, "MC")
check("and closes the dropdown", ns.UI.menuPanels[1]:IsShown(), false)
openMenu()
F.run(f.header.close, "OnClick")
check("closing the window closes the dropdown", ns.UI.menuPanels[1]:IsShown(), false)

-- the name prompt: a compact card, buttons right under the box and aligned to its right edge
SlashCmdList.RAIDHELPER("")
openMenu()
ns.UI.menuRoot.children[#L:All() + 3].a() -- "New list"
local P = f.prompt
check("prompt card shown", P.card:IsShown(), true)
check("body dimmed behind the card", P.dim:IsShown(), true)
local point, rel, relPoint, x, y = P.ok:GetPoint()
check("main button under the box, right edges aligned", table.concat({ point, relPoint, x, y }, ","), "TOPRIGHT,BOTTOMRIGHT,0,-10")
check("main button anchored to the box", rel, P.input)
point, rel, relPoint, x = P.cancel:GetPoint()
check("cancel just left of the main button", table.concat({ point, relPoint, x }, ","), "RIGHT,LEFT,-6")
check("main button stands out", P.ok.primary, true)
check("box as tall as a button row", select(2, P.input:GetSize()), 24)
check("focused box gets the accent border", P.input.border.color[1], ns.UI.ACCENT[1])
P.input:ClearFocus()
check("unfocused box: plain faint border", P.input.border.color[1] == 1 and P.input.border.color[4] < 0.5, true)
local tall = P.card:GetHeight()
F.run(P.cancel, "OnClick")
openMenu()
ns.UI.menuRoot.children[#L:All() + 6].a() -- "Delete list"
check("yes/no card is shorter", P.card:GetHeight() < tall, true)
check("yes/no: buttons under the question", select(2, P.ok:GetPoint()), P.title)
F.run(P.cancel, "OnClick")

-- world buffs in the window
P = f.prompt
SlashCmdList.RAIDHELPER("edit")
local wb = L:Create("Buffs")
L:SetActive("Buffs")
f.edit.search:SetText("")
F.run(f.edit.search, "OnTextChanged")
F.run(cat.rows[2], "OnClick") -- Rallying Cry of the Dragonslayer
F.run(cat.rows[4], "OnClick") -- Spirit of Zandalar
check("world buff added", wb.items[1].id, "buff:ony")
check("catalog: world buff row offers an add", cat.rows[3].right:GetText(), "+")
check("catalog: added world buff on list", cat.rows[2].right:GetText(), "on list")
local brow = f.edit.list.rows[1]
check("world buff row: no amount box", brow.qty:IsShown(), false)
check("world buff row: no -/+", brow.minus:IsShown() or brow.plus:IsShown(), false)
check("world buff row: can be removed", brow.remove:IsShown(), true)
F.run(brow, "OnEnter")
check("world buff tooltip is the spell", GameTooltip._SpellByID and GameTooltip._SpellByID[1], 22888)
F.world.bags = {}
F.world.auras = { [24425] = {} }
F.run(f.header.mode, "OnClick")
local crow = cv.list.rows
check("world buffs header", crow[1].header:GetText(), "WORLD BUFFS")
check("missing world buff says so", crow[2].count:GetText(), "Missing")
check("missing in red", (crow[2].count:GetTextColor()), 1)
check("active world buff", crow[3].count:GetText(), "Active")
check("active in green", (crow[3].count:GetTextColor()), 0.4)
F.world.auras = { [349981] = { points = { 0, 0, 0, 0, 4000, 0, 0, 0, 0, 0, 0, 0, 0 } } }
event("UNIT_AURA", "player")
F.flush()
check("booned world buff", crow[2].count:GetText() == "Booned" or crow[3].count:GetText() == "Booned", true)
check("buff changes refresh the window", cv.summary:GetText(), "1 missing")
check("buffs watched", core:IsEventRegistered("UNIT_AURA"), true)
event("UNIT_AURA", "target")
check("other units' buffs ignored", #F.timers, 0)
F.world.instanceID, F.world.instanceType = 469, "raid"
L:SetRaid(wb, 469, true)
event("ZONE_CHANGED_NEW_AREA")
F.flush()
check("raid reminder counts world buffs", last(), "|cff66ccffRaid Helper|r: 1 missing on your Buffs list. Type /rh to see what.")

-- worn gear shows as worn
local gear = L:Create("Gear")
L:SetActive("Gear")
L:Add(gear, 15138, 1)
F.world.equipped = { [15138] = true }
SlashCmdList.RAIDHELPER("")
SlashCmdList.RAIDHELPER("")
check("key items header", cv.list.rows[1].header:GetText(), "KEY ITEMS")
check("worn gear counted", cv.list.rows[2].count:GetText(), "1/1")
check("worn hint", cv.list.rows[2].bank:GetText(), "worn")
F.world.equipped = {}
W:Refresh()
check("not worn: missing", cv.list.rows[2].count:GetText(), "0/1")
check("no worn hint", cv.list.rows[2].bank:GetText(), "")

-- "Missing only" checkbox in the check view
local mo = L:Create("Filter")
L:SetActive("Filter")
L:Add(mo, 13510, 2) -- flask: missing
L:Add(mo, 13446, 5) -- healing: enough
L:Add(mo, 9421, 1)  -- healthstone: enough
F.world.bags = { [13510] = 1, [13446] = 5, [9421] = 1 }
F.world.equipped = {}
W:Show("check")
local box = cv.missingOnly
check("checkbox off by default", box.checked, false)
check("checkbox label", box.label:GetText(), "Missing only")
check("all items shown", #cv.list.data, 6) -- 3 headers, 3 items
F.run(box, "OnClick")
check("checkbox on", box.checked, true)
check("setting saved", ns.db.missingOnly, true)
check("check mark shown", box.mark:IsShown(), true)
check("only missing rows", #cv.list.data, 2)
check("header kept for a group with missing items", cv.list.data[1].header, "Flasks")
check("the missing item", cv.list.data[2].id, 13510)
check("summary still counts everything", cv.summary:GetText(), "1 missing")
F.world.bags[13510] = 2
W:Refresh()
check("nothing missing: no rows", #cv.list.data, 0)
check("nothing missing: says so", cv.empty:IsShown() and cv.empty:GetText(), "Nothing missing.")
W:Hide()
W:Show("check")
check("checkbox remembered", cv.missingOnly.checked, true)
F.run(box, "OnClick")
check("off again: everything", #cv.list.data, 6)
check("empty hint gone", cv.empty:IsShown(), false)


-- opening the bank: the event, then a second passes while the game fills in the bank's contents
local function openBank()
  event("BANKFRAME_OPENED")
  for _ = 1, 6 do
    F.world.now = F.world.now + 0.25
    F.flush()
  end
end

-- bank sync from the window
local bl = L:Create("Bank")
L:SetActive("Bank")
L:Add(bl, 13446, 10)
F.world.maxStack = { [13446] = 5 }
F.bags({}, 8)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 8)
F.world.equipped, F.world.bankOpen = {}, false
ns.db.autoSync = false -- by hand first; automatic further down
W:Hide()
openBank() -- event without the bank really open: nothing happens
check("not at the bank: window stays closed", W:IsShown(), false)
F.world.bankOpen = true
openBank()
check("at the bank with something to move: window opens", W:IsShown(), true)
check("and says so", last(), "|cff66ccffRaid Helper|r: at the bank: take 10, store 0. Click Sync to move them.")
check("bank bar shown", cv.bank:IsShown(), true)
check("auto checkbox in the bank bar", cv.bank.auto.label:GetText(), "Auto")
check("auto checkbox shows the setting", cv.bank.auto.checked, false)
check("bank bar says what it would move", cv.bank.text:GetText(), "Take 10 · Store 0")
check("list moved down under the bar", select(5, cv.list:GetPoint()), -(26 + 28))
check("no progress fill before syncing", cv.bank.fill:IsShown(), false)
F.run(cv.bank.sync, "OnClick")
check("sync running", ns.Bank.running, true)
check("button shows it's busy", cv.bank.sync.label:GetText(), "Moving")
check("progress text at the start", cv.bank.text:GetText(), "Moving 0 of 10")
F.flush()
F.unlock()
F.flush()
check("progress text after a stack", cv.bank.text:GetText(), "Moving 5 of 10")
check("progress fill shown", cv.bank.fill:IsShown(), true)
check("progress fill half", cv.bank.fill.fraction, 0.5)
for _ = 1, 50 do if not ns.Bank.running then break end F.unlock() F.flush() end
check("moved", F.count("bags", 13446), 10)
check("done message", last(), "|cff66ccffRaid Helper|r: Bank sync done: took 10, stored 0.")
check("bar: nothing left", cv.bank.text:GetText(), "Nothing to move")
check("progress fill gone when done", cv.bank.fill:IsShown(), false)
check("button back", cv.bank.sync.label:GetText(), "Sync")
F.world.bankOpen = false
event("BANKFRAME_CLOSED")
F.flush()
check("bank closed: bar hidden", cv.bank:IsShown(), false)
check("list back under the summary", select(5, cv.list:GetPoint()), -26)

-- /rh bank; visiting the bank with nothing to move doesn't open the window
F.world.bankOpen = true
L:SetQty(bl, 13446, 5)
SlashCmdList.RAIDHELPER("bank")
check("/rh bank runs the sync", ns.Bank.running, true)
for _ = 1, 50 do if not ns.Bank.running then break end F.unlock() F.flush() end
check("/rh bank stored the spare", F.count("bank", 13446), 5)
W:Hide()
openBank()
check("nothing to move: window stays closed", W:IsShown(), false)
F.world.bankOpen = false

-- auto sync: on by default, starts by itself when the bank opens with something to move
ns.db.autoSync = nil
L:SetQty(bl, 13446, 10)
F.bags({}, 8)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 8)
W:Hide()
F.world.bankOpen = true
openBank()
check("auto sync started by itself", ns.Bank.running, true)
check("window opens to show the bar", W:IsShown(), true)
check("says it's syncing", last(), "|cff66ccffRaid Helper|r: at the bank: syncing (take 10, store 0).")
check("auto checkbox on by default", cv.bank.auto.checked, true)
for _ = 1, 50 do if not ns.Bank.running then break end F.unlock() F.flush() end
check("auto sync moved everything", F.count("bags", 13446), 10)
-- turning it off from the bar
F.run(cv.bank.auto, "OnClick")
check("auto off saved", ns.db.autoSync, false)
L:SetQty(bl, 13446, 5)
W:Hide()
openBank()
check("auto off: no sync by itself", ns.Bank.running, false)
check("auto off: window opens with the button", W:IsShown(), true)
F.run(cv.bank.auto, "OnClick")
check("auto on again", ns.db.autoSync, true)
F.world.bankOpen = false

-- the game's error event reaches the sync and ends up in the report
L:SetQty(bl, 13446, 10)
F.bags({}, 8)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 8)
F.world.bankOpen = true
F.world.refuse = { [13446] = "Inventory is full." }
F.uiError = function(msg) event("UI_ERROR_MESSAGE", 3, msg) end
SlashCmdList.RAIDHELPER("bank")
for _ = 1, 50 do if not ns.Bank.running then break end F.unlock() F.flush() end
check("game error named in the report", last(), "|cff66ccffRaid Helper|r: Bank sync done: took 0, stored 0. Couldn't move Major Healing Potion (Inventory is full.).")
F.world.refuse, F.uiError, F.world.bankOpen = nil, nil, false

-- auto sync waits until the bank's contents stop arriving
L:SetQty(bl, 13446, 10)
F.bags({}, 8)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 8)
ns.db.autoSync = true
F.world.bankOpen = true
W:Hide()
event("BANKFRAME_OPENED")
F.flush()
check("right after opening: waits", ns.Bank.running, false)
F.world.now = F.world.now + 0.3
event("PLAYERBANKSLOTS_CHANGED")
F.flush()
check("bank items still arriving: still waits", ns.Bank.running, false)
F.world.now = F.world.now + 0.3
F.flush()
check("0.3 s after the last update: still waits", ns.Bank.running, false)
F.world.now = F.world.now + 0.3
F.flush()
check("quiet for half a second: syncs", ns.Bank.running, true)
for _ = 1, 50 do if not ns.Bank.running then break end F.unlock() F.flush() end
F.world.bankOpen = false
