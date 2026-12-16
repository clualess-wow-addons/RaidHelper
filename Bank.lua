local addonName, ns = ...

-- Bank sync: with the bank open, take from the bank what the active list is short of, and store in the bank
-- what your bags hold above the list amount. Only items on the list move; worn gear counts but never moves;
-- world buffs are skipped. One move at a time: the next waits until the game has unlocked the moved slots.
local Bank = {}
ns.Bank = Bank
Bank.running = false

local TICK, MAX_MOVES, MAX_TRIES, MAX_WAIT = 0.1, 400, 3, 50 -- MAX_WAIT in ticks (5 s)
local RETRY_PAUSE = 5 -- ticks before retrying a refused move, times the tries so far (0.5 s, then 1 s)

local function bagIDs()
  local ids = {}
  for b = BACKPACK_CONTAINER or 0, NUM_BAG_SLOTS or 4 do ids[#ids + 1] = b end
  return ids
end

local function bankIDs()
  local ids = { BANK_CONTAINER or -1 }
  local first = (NUM_BAG_SLOTS or 4) + 1
  for b = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do ids[#ids + 1] = b end
  return ids
end

-- asked at the moment it matters: open/close event pairs can get out of step in this client
function Bank:IsOpen()
  local pim, kinds = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
  if pim and pim.IsInteractingWithNpcOfType and kinds and kinds.Banker then
    return pim.IsInteractingWithNpcOfType(kinds.Banker) == true
  end
  return BankFrame ~= nil and BankFrame:IsShown() == true
end

-- every slot of your bags and the bank: { bag, slot, side = "bags"/"bank", family, id, count, locked }
local function snapshot()
  local slots = {}
  local function scan(ids, side)
    for _, bag in ipairs(ids) do
      local n = C_Container.GetContainerNumSlots(bag) or 0
      local family = 0
      if n > 0 then
        local _, f = C_Container.GetContainerNumFreeSlots(bag)
        family = f or 0
      end
      for slot = 1, n do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        slots[#slots + 1] = {
          bag = bag, slot = slot, side = side, family = family,
          id = info and info.itemID or nil, count = info and info.stackCount or 0, locked = info and info.isLocked or false,
        }
      end
    end
  end
  scan(bagIDs(), "bags")
  scan(bankIDs(), "bank")
  return slots
end

-- the item IDs that fill a list line: the item and its variants (improved healthstones, crystal colors...)
local function idsFor(id)
  local set = { [id] = true }
  for variant, plain in pairs(ns.SAME_ITEM or {}) do if plain == id then set[variant] = true end end
  return set
end

local function fits(slot, itemID)
  if slot.family == 0 then return true end -- a normal bag takes anything
  return bit.band(C_Item.GetItemFamily(itemID) or 0, slot.family) ~= 0
end

-- how many fit in one stack (C_Item.GetItemMaxStackSize takes a bag slot, not an item ID)
local function maxStack(id)
  local n = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id)
  if not n and C_Item.GetItemInfo then n = select(8, C_Item.GetItemInfo(id)) end
  return n or 1
end

-- where an item can go on a side: a stack of the same item with room first, then an empty slot that takes it
local function target(slots, side, id)
  local max = maxStack(id)
  for _, s in ipairs(slots) do
    if s.side == side and s.id == id and not s.locked and s.count < max then return s, max - s.count end
  end
  for _, s in ipairs(slots) do
    if s.side == side and not s.id and not s.locked and fits(s, id) then return s, max end
  end
end

local function counts(slots, it)
  local ids, inBags, worn = idsFor(it.id), 0, false
  for _, s in ipairs(slots) do if s.side == "bags" and s.id and ids[s.id] then inBags = inBags + s.count end end
  for id in pairs(ids) do if C_Item.IsEquippedItem(id) then worn = true end end
  return ids, inBags, inBags + (worn and 1 or 0)
end

-- the next move for the list: { from, to, count, dir = "take"/"store", item = list line's id }, or nil plus
-- "bags"/"bank" when something is left to do but there's no room. Stores come first: they free bag space for
-- takes. skip[id]: list lines to leave alone (items the game refused to move).
function Bank:NextMove(slots, list, skip)
  local blocked
  skip = skip or {}
  for _, it in ipairs(list.items) do
    if not ns.IsBuff(it.id) and not skip[it.id] then
      local ids, inBags, have = counts(slots, it)
      if have > it.qty and inBags > 0 then
        local spare = math.min(have - it.qty, inBags)
        local src -- the smallest stack first, so whole stacks move when they can
        for _, s in ipairs(slots) do
          if s.side == "bags" and s.id and ids[s.id] and not s.locked and (not src or s.count < src.count) then src = s end
        end
        if src then
          local to, room = target(slots, "bank", src.id)
          if to then return { from = src, to = to, count = math.min(spare, src.count, room), dir = "store", item = it.id } end
          blocked = blocked or "bank"
        end
      end
    end
  end
  for _, it in ipairs(list.items) do
    if not ns.IsBuff(it.id) and not skip[it.id] then
      local ids, _, have = counts(slots, it)
      if have < it.qty then
        local short = it.qty - have
        local src -- the smallest stack that covers the shortfall, else the biggest
        for _, s in ipairs(slots) do
          if s.side == "bank" and s.id and ids[s.id] and not s.locked then
            local covers, srcCovers = s.count >= short, src and src.count >= short
            if not src or (covers and not srcCovers) or (covers and s.count < src.count)
              or (not covers and not srcCovers and s.count > src.count) then
              src = s
            end
          end
        end
        if src then
          local to, room = target(slots, "bags", src.id)
          if to then return { from = src, to = to, count = math.min(short, src.count, room), dir = "take", item = it.id } end
          blocked = blocked or "bags"
        end
      end
    end
  end
  return nil, blocked
end

-- units the sync would take and store, and what would stop it; nil when the bank isn't open
function Bank:Preview(list)
  if not self:IsOpen() then return nil end
  local slots = snapshot()
  local take, store, blocked = 0, 0, nil
  for _ = 1, MAX_MOVES do
    local m
    m, blocked = self:NextMove(slots, list)
    if not m then break end
    if m.dir == "take" then take = take + m.count else store = store + m.count end
    m.to.id, m.to.count = m.from.id, m.to.count + m.count
    m.from.count = m.from.count - m.count
    if m.from.count == 0 then m.from.id = nil end
  end
  return take, store, blocked
end

local REASON = { bags = "your bags are full", bank = "your bank is full" }

local function changed() if Bank.onChange then Bank.onChange() end end

-- the game's own error while a sync runs (red error text, which some setups hide): kept to explain a refusal
function Bank:OnUIError(message)
  if self.running then self.lastError = message end
end

-- " Couldn't move X (reason), Y." for the items the game refused, or ""
local function refusals(self)
  if not self.failed or #self.failed == 0 then return "" end
  local parts = {}
  for _, f in ipairs(self.failed) do
    parts[#parts + 1] = ns.ItemName(f.id) .. (f.reason and (" (" .. f.reason .. ")") or "")
  end
  return " Couldn't move " .. table.concat(parts, ", ") .. "."
end

function Bank:Stop(reason)
  self.running = false
  if GetCursorInfo() then ClearCursor() end
  local done = ("took %d, stored %d"):format(self.took, self.stored)
  if reason then
    ns.Say(("Bank sync stopped: %s (%s).%s"):format(reason, done, refusals(self)))
  else
    ns.Say(("Bank sync done: %s.%s"):format(done, refusals(self)))
  end
  self.lastError = nil
  changed()
end

-- starts the sync; returns true, or nil after saying why not
function Bank:Sync(list)
  if self.running then return nil end
  if not self:IsOpen() then ns.Say("Open your bank first.") return nil end
  if InCombatLockdown() then ns.Say("Not in combat.") return nil end
  if GetCursorInfo() then ns.Say("Put down the item on your cursor first.") return nil end
  local take, store, blocked = self:Preview(list)
  if take + store == 0 then
    if blocked then ns.Say(("Bank sync stopped: %s (took 0, stored 0)."):format(REASON[blocked]))
    else ns.Say("Nothing to move.") end
    return nil
  end
  self.running, self.list, self.total = true, list, take + store
  self.took, self.stored, self.moves, self.tries, self.waited = 0, 0, 0, 0, 0
  self.lastKey, self.pending, self.lastError = nil, nil, nil
  self.skip, self.failed, self.pause = {}, {}, 0
  C_Timer.After(0, function() Bank:Tick() end)
  changed()
  return true
end

-- units moved so far and units planned at the start
function Bank:Progress()
  return (self.took or 0) + (self.stored or 0), self.total or 0
end

-- did the last move happen? The game keeps the item in its old slot, locked, until the server answers;
-- once the slot is unlocked, it happened if the slot lost items. Returns true while still waiting.
local function settle(self)
  local p = self.pending
  if not p then return false end
  local info = C_Container.GetContainerItemInfo(p.bag, p.slot)
  if info and info.isLocked then return true end
  self.pending = nil
  local now = (info and info.itemID == p.id) and info.stackCount or 0
  if now < p.before then
    if p.dir == "take" then self.took = self.took + p.count else self.stored = self.stored + p.count end
    changed()
  end
  return false
end

local function later() C_Timer.After(TICK, function() Bank:Tick() end) end

function Bank:Tick()
  if not self.running then return end
  settle(self)
  if not self:IsOpen() then return self:Stop("the bank closed") end
  if InCombatLockdown() then return self:Stop("combat started") end
  if self.pause > 0 then -- waiting before retrying a refused move
    self.pause = self.pause - 1
    return later()
  end
  local slots = snapshot()
  for _, s in ipairs(slots) do
    if s.locked then -- the game hasn't confirmed a move yet
      self.waited = self.waited + 1
      if self.waited > MAX_WAIT then return self:Stop("items stayed locked") end
      return later()
    end
  end
  self.waited = 0
  local m, blocked = self:NextMove(slots, self.list, self.skip)
  if not m then return self:Stop(blocked and REASON[blocked]) end
  local key = table.concat({ m.from.bag, m.from.slot, m.from.count, m.to.bag, m.to.slot, m.count }, ":")
  if key == self.lastKey then
    if self.pausedFor ~= key then
      self.tries = self.tries + 1
      if self.tries >= MAX_TRIES then
        -- the game keeps refusing this one: leave it, remember why, carry on with the rest
        self.skip[m.item] = true
        self.failed[#self.failed + 1] = { id = m.item, reason = self.lastError }
        self.tries, self.lastKey, self.pausedFor = 0, nil, nil
        return later()
      end
      -- the game refused it: maybe its view of the bank wasn't complete yet; pause, then try again
      self.pause, self.pausedFor = RETRY_PAUSE * self.tries, key
      return later()
    end
    self.pausedFor = nil -- the pause is over: try it again now
  else
    self.tries, self.pausedFor = 0, nil
  end
  self.lastKey = key
  self.moves = self.moves + 1
  if self.moves > MAX_MOVES then return self:Stop("too many moves") end
  self.lastError = nil -- an error from here on belongs to this attempt
  self.pending = { bag = m.from.bag, slot = m.from.slot, id = m.from.id, before = m.from.count, count = m.count, dir = m.dir }
  if m.count < m.from.count then
    C_Container.SplitContainerItem(m.from.bag, m.from.slot, m.count)
  else
    C_Container.PickupContainerItem(m.from.bag, m.from.slot)
  end
  C_Container.PickupContainerItem(m.to.bag, m.to.slot)
  if GetCursorInfo() then ClearCursor() end -- it didn't land: put it back where it was
  later()
end
