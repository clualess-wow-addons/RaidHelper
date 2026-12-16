-- Fake WoW client for offline tests. The fakes read F.world, which F.reset() replaces with a fresh world.
-- World layout:
--   bags[itemID] = count in your bags, bank[itemID] = count in your bank (counted only with includeBank),
--   names[itemID] = name the client knows (nil = not cached yet), instanceID, instanceType ("none"/"raid"/...),
--   cursor = { "item", itemID } (what you're dragging), character = { name, realm }, frames (CreateFrame calls),
--   auras[spellId] = aura data of your buffs, spellNames[spellId] = client spell name,
--   equipped[itemID] = true for gear you're wearing (bag counts don't include it)
local F = {}

function F.reset()
  F.printed, F.timers, F.cursorItem, F.inflight = {}, {}, nil, {}
  F.world = {
    bags = {}, bank = {}, names = {}, instanceID = 0, instanceType = "none", cursor = nil,
    character = { "Fakecrits", "Firemaw" }, frames = 0, now = 100, requested = {},
    auras = {}, spellNames = {}, equipped = {},
    containers = nil, bankOpen = false, maxStack = {}, family = {}, moves = 0,
  }
end
F.reset()

bit = { band = function(a, b) return a & b end }
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
GetTime = function() return F.world.now end

-- ---------- items ----------
-- ---------- bags and bank ----------
-- F.world.containers[bag] = { family = 0, slots = { [slot] = { id, count, locked } } } with F.bags(...) / F.bank(...);
-- bag 0-4 are your bags, -1 and 5-10 the bank. Like the real client, a move only happens when the server
-- answers: placing locks the source (and a filled target) and F.unlock() carries the moves out.
BACKPACK_CONTAINER, NUM_BAG_SLOTS, BANK_CONTAINER, NUM_BANKBAGSLOTS = 0, 4, -1, 6
Enum = { PlayerInteractionType = { Banker = 8 } }
C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(t)
  return t == Enum.PlayerInteractionType.Banker and F.world.bankOpen == true
end }
local function bagSize(bag) local c = F.world.containers and F.world.containers[bag] return c and c.size or 0 end
local function slotOf(bag, slot) local c = F.world.containers and F.world.containers[bag] return c and c.slots[slot] end
-- F.bags({ {id, count}, ... }, size) fills bag 0; F.bank({...}, size) fills bank container -1; nil entries are empty slots
local function fill(bag, items, size)
  F.world.containers = F.world.containers or {}
  local c = { size = size or 16, family = 0, slots = {} }
  for i = 1, c.size do
    local it = items[i]
    if it and it[1] then c.slots[i] = { id = it[1], count = it[2] or 1, locked = false } end
  end
  F.world.containers[bag] = c
  return c
end
function F.bags(items, size) return fill(0, items, size) end
function F.bank(items, size) return fill(-1, items, size) end
F.inflight = {}
function F.unlock()
  for _, m in ipairs(F.inflight) do
    local src = F.world.containers[m.fromBag].slots[m.fromSlot]
    local c = F.world.containers[m.toBag]
    local dst = c.slots[m.toSlot]
    if dst then dst.count = dst.count + m.count else c.slots[m.toSlot] = { id = m.id, count = m.count, locked = false } end
    src.count = src.count - m.count
    if src.count == 0 then F.world.containers[m.fromBag].slots[m.fromSlot] = nil end
  end
  F.inflight = {}
  for _, c in pairs(F.world.containers or {}) do for _, s in pairs(c.slots) do s.locked = false end end
end
function F.count(side, id)
  local n = 0
  for bag, c in pairs(F.world.containers or {}) do
    local isBank = bag == -1 or bag > 4
    if (side == "bank") == isBank then for _, s in pairs(c.slots) do if s.id == id then n = n + s.count end end end
  end
  return n
end
local function maxStack(id) return F.world.maxStack[id] or 20 end
F.cursorItem = nil -- { id, count, bag, slot } while the fake cursor holds something
C_Container = {
  GetContainerNumSlots = function(bag) return bagSize(bag) end,
  GetContainerItemInfo = function(bag, slot)
    local s = slotOf(bag, slot)
    if s then return { itemID = s.id, stackCount = s.count, isLocked = s.locked } end
  end,
  GetContainerNumFreeSlots = function(bag)
    local c = F.world.containers and F.world.containers[bag]
    if not c then return 0, 0 end
    local free = 0
    for i = 1, c.size do if not c.slots[i] then free = free + 1 end end
    return free, c.family
  end,
  SplitContainerItem = function(bag, slot, count)
    local s = slotOf(bag, slot)
    assert(s and not s.locked and count < s.count and not F.cursorItem, "bad split")
    F.cursorItem = { id = s.id, count = count, bag = bag, slot = slot }
  end,
  PickupContainerItem = function(bag, slot)
    local s = slotOf(bag, slot)
    local cur = F.cursorItem
    if not cur then
      assert(s and not s.locked, "pick up from an empty or locked slot")
      F.cursorItem = { id = s.id, count = s.count, bag = bag, slot = slot }
      return
    end
    local c = F.world.containers[bag]
    assert(c and slot >= 1 and slot <= c.size, "place outside a bag")
    -- F.world.refuse[itemID] = "the game's error": the item stays on the cursor, the error fires
    local refused = F.world.refuse and F.world.refuse[cur.id]
    if refused then
      if F.uiError then F.uiError(refused) end
      return
    end
    local src = slotOf(cur.bag, cur.slot)
    if s then
      assert(s.id == cur.id and not s.locked and s.count + cur.count <= maxStack(cur.id), "bad place")
      s.locked = true
    end
    src.locked = true -- the item stays where it was, locked, until the server answers
    F.inflight[#F.inflight + 1] = { fromBag = cur.bag, fromSlot = cur.slot, toBag = bag, toSlot = slot, id = cur.id, count = cur.count }
    F.cursorItem = nil
    F.world.moves = F.world.moves + 1
  end,
}

C_Item = {
  -- counts bag 0-4 (and the bank with includeBank) from the containers when the test set them up,
  -- otherwise from the bags/bank maps
  GetItemCount = function(id, includeBank)
    if F.world.containers then
      return F.count("bags", id) + (includeBank and F.count("bank", id) or 0)
    end
    local n = F.world.bags[id] or 0
    if includeBank then n = n + (F.world.bank[id] or 0) end
    return n
  end,
  -- like the real client: the plain one takes an item location (a bag slot), not an item ID
  GetItemMaxStackSize = function(location)
    if type(location) ~= "table" then
      error("bad argument #1 to 'GetItemMaxStackSize' (Usage: local stackSize = C_Item.GetItemMaxStackSize(itemLocation))")
    end
    return 1
  end,
  GetItemMaxStackSizeByID = function(id) return maxStack(id) end,
  GetItemFamily = function(id) return F.world.family[id] or 0 end,
  GetItemNameByID = function(id) return F.world.names[id] end,
  GetItemIconByID = function(id) return 1000000 + id end,
  RequestLoadItemDataByID = function(id) F.world.requested[id] = true end,
  IsEquippedItem = function(id) return F.world.equipped[id] == true end,
}
-- ---------- spells and your buffs ----------
-- auras[spellId] = aura data (e.g. { points = {...} }) for a buff on you
C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
  local a = F.world.auras[id]
  if a then a.spellId = id return a end
end }
C_Spell = {
  GetSpellName = function(id) return F.world.spellNames[id] end,
  GetSpellTexture = function(id) return 2000000 + id end,
}

GetCursorInfo = function()
  if F.cursorItem then return "item", F.cursorItem.id end
  local c = F.world.cursor if c then return c[1], c[2] end
end
ClearCursor = function() F.world.cursor = nil F.cursorItem = nil end
GetCurrentKeyBoardFocus = function() return F.world.focus end

-- ---------- character, zone ----------
UnitName = function(t) if t == "player" then return F.world.character[1] end end
GetRealmName = function() return F.world.character[2] end
GetNormalizedRealmName = function() return (F.world.character[2]:gsub("[%s%-]", "")) end
GetInstanceInfo = function()
  return "Zone", F.world.instanceType, 0, "", 40, 0, false, F.world.instanceID
end
InCombatLockdown = function() return false end
IsShiftKeyDown = function() return F.world.shift == true end

-- timers run when the test calls F.flush()
F.timers = {}
C_Timer = { After = function(_, fn) F.timers[#F.timers + 1] = fn end }
function F.flush()
  local list = F.timers
  F.timers = {}
  for _, fn in ipairs(list) do fn() end
end

-- ---------- misc globals ----------
CreateColor = function(r, g, b, a)
  return { r = r, g = g, b = b, a = a or 1, GetRGBA = function(c) return c.r, c.g, c.b, c.a end }
end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
UISpecialFrames = {}
SlashCmdList = {}

-- context menus: F.menu is the recorded root of the last menu opened
local function menuNode(kind, text, a, b)
  local node = { kind = kind, text = text, a = a, b = b, children = {} }
  for _, k in ipairs({ "Title", "Checkbox", "Radio", "Button", "Divider" }) do
    node["Create" .. k] = function(self, t, x, y)
      local child = menuNode(k, t, x, y)
      self.children[#self.children + 1] = child
      return child
    end
  end
  return node
end
MenuUtil = { CreateContextMenu = function(owner, generator)
  F.menu = menuNode("Root")
  generator(owner, F.menu)
end }
function F.findMenu(node, text)
  if node.text == text then return node end
  for _, c in ipairs(node.children) do local hit = F.findMenu(c, text) if hit then return hit end end
end

-- ---------- frames ----------
-- Generic recorder: SetX(...) stores the arguments, GetX() returns them; Show/Hide/IsShown keep state;
-- CreateTexture/CreateFontString return new fake objects; everything else is a no-op.
local frameMeta
local function newObject(kind, name, parent)
  local o = { _kind = kind, _shown = true, _parent = parent, _scripts = {}, _events = {} }
  setmetatable(o, frameMeta)
  if name then _G[name] = o end
  return o
end
frameMeta = { __index = function(self, k)
  if k == "Show" then return function(s)
    local was = s._shown
    s._shown = true
    if not was and s._scripts.OnShow then s._scripts.OnShow(s) end
  end end
  if k == "Hide" then return function(s)
    local was = s._shown
    s._shown = false
    if was and s._scripts.OnHide then s._scripts.OnHide(s) end
  end end
  if k == "SetShown" then return function(s, v) s._shown = v and true or false end end
  if k == "IsShown" then return function(s) return s._shown end end
  if k == "IsVisible" then return function(s)
    local p = s
    while p do if not p._shown then return false end p = p._parent end
    return true
  end end
  if k == "GetParent" then return function(s) return s._parent end end
  if k == "SetParent" then return function(s, p) s._parent = p end end
  if k == "SetScript" then return function(s, ev, fn) s._scripts[ev] = fn end end
  if k == "GetScript" then return function(s, ev) return s._scripts[ev] end end
  if k == "HookScript" then return function(s, ev, fn) local old = s._scripts[ev]
    s._scripts[ev] = function(...) if old then old(...) end fn(...) end end end
  if k == "RegisterEvent" then return function(s, ev) s._events[ev] = true end end
  if k == "UnregisterEvent" then return function(s, ev) s._events[ev] = nil end end
  if k == "IsEventRegistered" then return function(s, ev) return s._events[ev] == true end end
  if k == "CreateTexture" or k == "CreateFontString" then
    return function(s, name) return newObject(k:sub(7), name, s) end
  end
  if k == "GetName" then return function(s) return s._name end end
  if k == "GetText" then return function(s) local v = rawget(s, "_Text") return v and v[1] or "" end end
  if k == "GetNumber" then return function(s) local v = rawget(s, "_Text") return tonumber(v and v[1] or "") or 0 end end
  -- a frame set to fill another takes that frame's height, like the real layout engine
  if k == "GetHeight" then return function(s)
    local all = rawget(s, "_AllPoints")
    if all then local t = all[1] or s._parent return t and t:GetHeight() or 0 end
    local v = rawget(s, "_Height")
    if v then return v[1] end
    local size = rawget(s, "_Size")
    return size and size[2] or 0
  end end
  if k == "GetFrameLevel" then return function(s) local v = rawget(s, "_FrameLevel") return v and v[1] or 1 end end
  if k == "HasFocus" then return function(s) return rawget(s, "_focus") == true end end
  -- focus like the client: one box at a time, gained/lost scripts fire
  if k == "SetFocus" then return function(s)
    if F.world.focus == s then return end
    if F.world.focus then F.world.focus:ClearFocus() end
    rawset(s, "_focus", true)
    F.world.focus = s
    local fn = s._scripts.OnEditFocusGained
    if fn then fn(s) end
  end end
  if k == "ClearFocus" then return function(s)
    if rawget(s, "_focus") ~= true then return end
    rawset(s, "_focus", false)
    if F.world.focus == s then F.world.focus = nil end
    local fn = s._scripts.OnEditFocusLost
    if fn then fn(s) end
  end end
  if k == "HighlightText" then return function(s) rawset(s, "_highlighted", true) end end
  if type(k) == "string" and k:sub(1, 3) == "Set" then
    local field = "_" .. k:sub(4)
    return function(s, ...) rawset(s, field, { ... }) end
  end
  if type(k) == "string" and k:sub(1, 3) == "Get" then
    local field = "_" .. k:sub(4)
    return function(s) local v = rawget(s, field) if v then return table.unpack(v) end end
  end
  if type(k) == "string" and k:sub(1, 1) ~= "_" then return function() end end
end }
F.newObject = newObject

CreateFrame = function(kind, name, parent, template)
  F.world.frames = F.world.frames + 1
  local o = newObject(kind, name, parent)
  o._name = name
  o._template = template
  return o
end
UIParent = newObject("Frame", "UIParent")
GameTooltip = newObject("GameTooltip", "GameTooltip")
DEFAULT_CHAT_FRAME = newObject("ScrollingMessageFrame", "DEFAULT_CHAT_FRAME")
rawset(DEFAULT_CHAT_FRAME, "AddMessage", function(_, text) F.printed[#F.printed + 1] = text end)

-- ---------- helpers ----------
-- runs a frame script with the frame as self
function F.run(frame, script, ...)
  local fn = frame:GetScript(script)
  assert(fn, "no " .. script .. " script")
  return fn(frame, ...)
end

-- ---------- loading the addon ----------
function F.load(...)
  local ns = {}
  for i = 1, select("#", ...) do
    local file = select(i, ...)
    local chunk = assert(loadfile(file))
    chunk("RaidHelper", ns)
  end
  return ns
end

return F
