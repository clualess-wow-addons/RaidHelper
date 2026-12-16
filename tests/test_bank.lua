-- bank sync: take what the active list is short of from the bank, store what's above the list amount
local ns = F.load("Catalog.lua", "Gear.lua", "Lists.lua", "Check.lua", "Bank.lua")
ns.Say = function(msg) F.printed[#F.printed + 1] = msg end
local B, L = ns.Bank, ns.Lists
local function last() return F.printed[#F.printed] or "" end
-- drive the mover like the server would: unlock the moved slots, then let the next tick run
local function run()
  for _ = 1, 300 do
    if not B.running then return end
    F.unlock()
    F.flush()
  end
end
local function fresh()
  L:Bind({}, "Fakecrits - Firemaw")
  local l = L:Active()
  F.world.containers, F.cursorItem, F.world.moves = nil, nil, 0
  F.world.equipped, F.world.bankOpen = {}, true
  return l
end

-- take the shortfall, store the spare; partial stacks first; other items and world buffs untouched
local list = fresh()
L:Add(list, 13446, 10) -- Major Healing Potion, stacks of 5
L:Add(list, 13510, 2)  -- Flask of the Titans, no stacking
L:Add(list, 12404, 5)  -- Dense Sharpening Stone, stacks of 20
L:Add(list, "buff:ony", 1)
F.world.maxStack = { [13446] = 5, [13510] = 1, [12404] = 20, [6948] = 1 }
F.bags({ { 13446, 4 }, { 12404, 8 }, nil, nil, nil, { 6948, 1 } }, 8)
F.bank({ { 13446, 5 }, { 13446, 5 }, { 13446, 5 }, { 13510, 1 }, { 13510, 1 }, { 13510, 1 }, { 12404, 20 } }, 12)
local take, store = B:Preview(list)
check("preview: units to take", take, 8)
check("preview: units to store", store, 3)
check("preview moves nothing", F.world.moves, 0)
local changes = 0
B.onChange = function() changes = changes + 1 end
check("sync starts", B:Sync(list), true)
check("running", B.running, true)
check("progress: total planned", select(2, B:Progress()), 11)
check("progress: nothing done yet", (B:Progress()), 0)
F.flush()
F.unlock()
F.flush()
check("progress: first move counted", (B:Progress()) > 0, true)
check("each landed move redraws", changes >= 2, true)
run()
check("progress: all done", (B:Progress()), 11)
B.onChange = nil
check("healing topped up to 10", F.count("bags", 13446), 10)
check("partial stack filled first", F.world.containers[0].slots[1].count, 5)
check("flasks taken", F.count("bags", 13510), 2)
check("stones down to 5", F.count("bags", 12404), 5)
check("spare stones stored", F.count("bank", 12404), 23)
check("hearthstone untouched", F.count("bags", 6948), 1)
check("finished", B.running, false)
check("tells you", last(), "Bank sync done: took 8, stored 3.")
check("cursor left empty", F.cursorItem, nil)
take, store = B:Preview(list)
check("nothing left to do", take + store, 0)
check("nothing to move", B:Sync(list), nil)
check("says so", last(), "Nothing to move.")

-- refusals: bank closed, in combat, something on the cursor
F.world.bankOpen = false
check("bank closed: no preview", B:Preview(list), nil)
check("bank closed: refuses", B:Sync(list), nil)
check("bank closed: says so", last(), "Open your bank first.")
F.world.bankOpen = true
InCombatLockdown = function() return true end
check("in combat: refuses", B:Sync(list), nil)
check("in combat: says so", last(), "Not in combat.")
InCombatLockdown = function() return false end
list = fresh()
L:Add(list, 13446, 2)
F.bags({}, 4)
F.bank({ { 13446, 5 } }, 4)
F.world.cursor = { "item", 1234 }
check("cursor busy: refuses", B:Sync(list), nil)
check("cursor busy: says so", last(), "Put down the item on your cursor first.")
F.world.cursor = nil

-- waits for the server between moves
list = fresh()
L:Add(list, 13446, 10)
F.world.maxStack = { [13446] = 5 }
F.bags({}, 4)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 4)
B:Sync(list)
F.flush()
check("first move done", F.world.moves, 1)
F.flush()
F.flush()
check("waits while slots are locked", F.world.moves, 1)
check("not counted before the server answers", (B:Progress()), 0)
F.unlock()
F.flush()
check("counted once it lands", (B:Progress()), 5)
run()
check("then carries on", F.count("bags", 13446), 10)
check("moves the server confirmed late are still counted", last(), "Bank sync done: took 10, stored 0.")

-- full bags: moves what fits, stops and says why; special bags (soul bags) don't take potions
list = fresh()
L:Add(list, 13446, 10)
F.world.maxStack = { [13446] = 5, [6948] = 1 }
F.bags({ { 6948, 1 }, nil }, 2)
F.world.containers[1] = { size = 4, family = 0x100, slots = {} }
F.bank({ { 13446, 5 }, { 13446, 5 } }, 4)
B:Sync(list)
run()
check("full bags: what fits", F.count("bags", 13446), 5)
check("nothing in the soul bag", next(F.world.containers[1].slots), nil)
check("full bags: says so", last(), "Bank sync stopped: your bags are full (took 5, stored 0).")

-- full bank: same for storing
list = fresh()
L:Add(list, 12404, 1)
F.world.maxStack = { [12404] = 20, [6948] = 1 }
F.bags({ { 12404, 6 } }, 4)
F.bank({ { 6948, 1 } }, 1)
B:Sync(list)
run()
check("full bank: says so", last(), "Bank sync stopped: your bank is full (took 0, stored 0).")
check("full bank: nothing lost", F.count("bags", 12404), 6)

-- the bank closing stops it
list = fresh()
L:Add(list, 13446, 10)
F.world.maxStack = { [13446] = 5 }
F.bags({}, 4)
F.bank({ { 13446, 5 }, { 13446, 5 } }, 4)
B:Sync(list)
F.flush()
F.unlock()
F.world.bankOpen = false
F.flush()
check("bank closed mid-way: stopped", B.running, false)
check("bank closed mid-way: says so", last(), "Bank sync stopped: the bank closed (took 5, stored 0).")

-- variants count and move: an improved healthstone in the bank fills a Major Healthstone line
list = fresh()
L:Add(list, 9421, 1)
F.world.maxStack = { [19013] = 1 }
F.bags({}, 4)
F.bank({ { 19013, 1 } }, 4)
B:Sync(list)
run()
check("variant taken from the bank", F.count("bags", 19013), 1)

-- worn gear counts but never moves; a spare copy in your bags is stored
list = fresh()
L:Add(list, 15138, 1)
F.world.equipped = { [15138] = true }
F.world.maxStack = { [15138] = 1 }
F.bags({ { 15138, 1 } }, 4)
F.bank({}, 4)
check("worn plus spare: one to store", select(2, B:Preview(list)), 1)
B:Sync(list)
run()
check("spare stored", F.count("bank", 15138), 1)
check("bags empty of it", F.count("bags", 15138), 0)

-- a move the server never carries out stops instead of looping
list = fresh()
L:Add(list, 13446, 2)
F.world.maxStack = { [13446] = 5 }
F.bags({}, 4)
F.bank({ { 13446, 5 } }, 4)
local realPickup = C_Container.PickupContainerItem
local realSplit = C_Container.SplitContainerItem
C_Container.PickupContainerItem = function() F.world.moves = F.world.moves + 1 end
C_Container.SplitContainerItem = function() end
B:Sync(list)
run()
C_Container.PickupContainerItem, C_Container.SplitContainerItem = realPickup, realSplit
check("stuck move: finished", B.running, false)
check("stuck move: names the item", last(), "Bank sync done: took 0, stored 0. Couldn't move Major Healing Potion.")
check("stuck move: gave up after a few tries", F.world.moves <= 8, true)

-- an item the game refuses is skipped, the rest still moves, and the game's reason is reported
list = fresh()
L:Add(list, 13510, 1) -- refused
L:Add(list, 13446, 5)
F.world.maxStack = { [13510] = 1, [13446] = 5 }
F.world.refuse = { [13510] = "That item can't go in that container." }
F.uiError = function(msg) B:OnUIError(msg) end
F.bags({}, 4)
F.bank({ { 13510, 1 }, { 13446, 5 } }, 4)
B:Sync(list)
run()
check("refused item stays in the bank", F.count("bank", 13510), 1)
check("the rest still moves", F.count("bags", 13446), 5)
check("finished, naming the item and the game's reason", last(),
  "Bank sync done: took 5, stored 0. Couldn't move Flask of the Titans (That item can't go in that container.).")
check("cursor left empty", F.cursorItem, nil)
F.world.refuse, F.uiError = nil, nil
B:OnUIError("You can't do that while moving.")
check("errors outside a sync are ignored", B.lastError, nil)

-- a refused move is retried after a pause (0.5 s, then 1 s), so late bank data can arrive first
list = fresh()
L:Add(list, 13446, 5)
F.world.maxStack = { [13446] = 5 }
F.world.refuse = { [13446] = "Couldn't split those items." }
F.world.attempts = 0
local placeAttempts = 0
F.uiError = function(msg) placeAttempts = placeAttempts + 1 B:OnUIError(msg) end
F.bags({}, 4)
F.bank({ { 13446, 5 } }, 4)
B:Sync(list)
for _ = 1, 4 do F.flush() end
check("first try, then a pause", placeAttempts, 1)
for _ = 1, 4 do F.flush() end
check("second try after about half a second", placeAttempts, 2)
for _ = 1, 40 do if not B.running then break end F.flush() end
check("three tries in all", placeAttempts, 3)
check("then skipped with the reason", last(), "Bank sync done: took 0, stored 0. Couldn't move Major Healing Potion (Couldn't split those items.).")
F.world.refuse, F.uiError = nil, nil
