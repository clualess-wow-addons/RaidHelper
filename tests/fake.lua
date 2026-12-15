-- Fake WoW client for offline tests. The fakes read F.world, which F.reset() replaces with a fresh world.
-- World layout:
--   bags[itemID] = count in your bags, bank[itemID] = count in your bank (counted only with includeBank),
--   names[itemID] = name the client knows (nil = not cached yet), instanceID, instanceType ("none"/"raid"/...),
--   cursor = { "item", itemID } (what you're dragging), character = { name, realm }, frames (CreateFrame calls),
--   auras[spellId] = aura data of your buffs, spellNames[spellId] = client spell name,
--   equipped[itemID] = true for gear you're wearing (bag counts don't include it)
local F = {}

function F.reset()
  F.printed, F.timers = {}, {}
  F.world = {
    bags = {}, bank = {}, names = {}, instanceID = 0, instanceType = "none", cursor = nil,
    character = { "Fakecrits", "Firemaw" }, frames = 0, now = 100, requested = {},
    auras = {}, spellNames = {}, equipped = {},
  }
end
F.reset()

wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
GetTime = function() return F.world.now end

-- ---------- items ----------
C_Item = {
  GetItemCount = function(id, includeBank)
    local n = F.world.bags[id] or 0
    if includeBank then n = n + (F.world.bank[id] or 0) end
    return n
  end,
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

GetCursorInfo = function() local c = F.world.cursor if c then return c[1], c[2] end end
ClearCursor = function() F.world.cursor = nil end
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
