local addonName, ns = ...

-- Your consumable lists, saved account-wide per character (so you can copy another character's list).
-- RaidHelperDB.chars["Name - Realm"] = { lists = { { name, items = { { id, qty } }, raids = { [instanceID] = true } } },
--                                        active = "<list name>" }
local Lists = {}
ns.Lists = Lists

local MAX_QTY = 999
Lists.MAX_NAME = 40
local db, char, charKey

local function newList(name)
  return { name = name, items = {}, raids = {} }
end

local function repair(c)
  if type(c.lists) ~= "table" then c.lists = {} end
  for i = #c.lists, 1, -1 do
    local l = c.lists[i]
    if type(l) ~= "table" or type(l.name) ~= "string" or l.name == "" then
      table.remove(c.lists, i)
    else
      if type(l.items) ~= "table" then l.items = {} end
      if type(l.raids) ~= "table" then l.raids = {} end
    end
  end
  if #c.lists == 0 then c.lists[1] = newList("Default") end
  local found = false
  for _, l in ipairs(c.lists) do if l.name == c.active then found = true end end
  if not found then c.active = c.lists[1].name end
end

function Lists:Bind(savedDB, key)
  db, charKey = savedDB, key
  db.chars = db.chars or {}
  db.chars[key] = db.chars[key] or {}
  char = db.chars[key]
  repair(char)
end

function Lists:CharKey() return charKey end
function Lists:All() return char.lists end

function Lists:Get(name)
  if not name then return nil end
  local lower = name:lower()
  for _, l in ipairs(char.lists) do if l.name:lower() == lower then return l end end
end

function Lists:Active() return self:Get(char.active) or char.lists[1] end

function Lists:SetActive(name)
  local l = self:Get(name)
  if not l then return false end
  char.active = l.name
  return true
end

local function checkName(name, except)
  name = strtrim(name or "")
  if name == "" then return nil, "Enter a name." end
  local other = Lists:Get(name)
  if other and other ~= except then return nil, "A list with that name already exists." end
  return name
end

-- base if it's free, otherwise base with a number; always within MAX_NAME characters
function Lists:FreeName(base)
  base = strtrim(base or ""):sub(1, self.MAX_NAME)
  if base ~= "" and not self:Get(base) then return base end
  for i = 2, 999 do
    local tail = " " .. i
    local name = strtrim(base:sub(1, self.MAX_NAME - #tail)) .. tail
    if not self:Get(name) then return name end
  end
end

function Lists:Create(name)
  local ok, err = checkName(name)
  if not ok then return nil, err end
  local l = newList(ok)
  char.lists[#char.lists + 1] = l
  return l
end

function Lists:Rename(list, name)
  local ok, err = checkName(name, list)
  if not ok then return nil, err end
  local wasActive = self:Active() == list
  list.name = ok
  if wasActive then char.active = ok end
  return true
end

function Lists:Delete(list)
  if #char.lists <= 1 then return nil, "You need at least one list." end
  for i, l in ipairs(char.lists) do
    if l == list then table.remove(char.lists, i) break end
  end
  if not self:Get(char.active) then char.active = char.lists[1].name end
  return true
end

-- a new list with src's items (from this or another character); raid links aren't copied
function Lists:Copy(src, name)
  local l, err = self:Create(name)
  if not l then return nil, err end
  for _, it in ipairs(src.items) do l.items[#l.items + 1] = { id = it.id, qty = it.qty } end
  return l
end

-- ---------- items ----------
local function find(list, id)
  for i, it in ipairs(list.items) do if it.id == id then return it, i end end
end

function Lists:Qty(list, id)
  local it = find(list, id)
  return it and it.qty or 0
end

-- adds the item with qty unless it's already on the list; returns whether it was added
function Lists:Add(list, id, qty)
  if find(list, id) then return false end
  list.items[#list.items + 1] = { id = id, qty = math.max(1, math.min(MAX_QTY, math.floor(qty or 1))) }
  return true
end

function Lists:SetQty(list, id, qty)
  qty = math.max(0, math.min(MAX_QTY, math.floor(tonumber(qty) or 0)))
  local it = find(list, id)
  if qty == 0 then
    if it then self:Remove(list, id) end
  elseif it then
    it.qty = qty
  else
    list.items[#list.items + 1] = { id = id, qty = qty }
  end
end

function Lists:Remove(list, id)
  local _, i = find(list, id)
  if i then table.remove(list.items, i) end
end

-- ---------- raids ----------
-- a raid belongs to at most one of your lists
function Lists:SetRaid(list, instanceID, on)
  for _, l in ipairs(char.lists) do l.raids[instanceID] = nil end
  if on then list.raids[instanceID] = true end
end

function Lists:ForRaid(instanceID)
  if not instanceID then return nil end
  for _, l in ipairs(char.lists) do if l.raids[instanceID] then return l end end
end

-- entering a zone: switch to the list linked to it; returns the list when it switched
function Lists:OnZone(instanceID)
  local l = self:ForRaid(instanceID)
  if l and self:Active() ~= l then
    char.active = l.name
    return l
  end
end

-- ---------- other characters ----------
function Lists:OtherCharacters()
  local out = {}
  for key, c in pairs(db.chars) do
    if key ~= charKey and type(c) == "table" and type(c.lists) == "table" and #c.lists > 0 then out[#out + 1] = key end
  end
  table.sort(out)
  return out
end

function Lists:ListsOf(key)
  local c = db.chars[key]
  return c and c.lists or {}
end
