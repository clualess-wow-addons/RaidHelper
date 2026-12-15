local addonName, ns = ...

-- Counting what you carry against a list, item names and icons, and searching the built-in catalog.
local QUESTION_MARK = 134400

-- the catalog's categories: world buffs (as "buff:<key>" entries), key items, consumables, then gear
local categories
local function allCategories()
  if categories then return categories end
  categories = {}
  if ns.WORLD_BUFFS then
    local items = {}
    for _, b in ipairs(ns.WORLD_BUFFS) do
      items[#items + 1] = { id = "buff:" .. b.key, name = b.name, qty = 1, buff = b }
    end
    categories[1] = { name = "World buffs", items = items }
  end
  if ns.KEY_ITEMS then categories[#categories + 1] = ns.KEY_ITEMS end
  for _, cat in ipairs(ns.CATALOG or {}) do categories[#categories + 1] = cat end
  for _, cat in ipairs(ns.GEAR_NATURE or {}) do categories[#categories + 1] = cat end -- AQ40 before Naxx
  for _, cat in ipairs(ns.GEAR or {}) do categories[#categories + 1] = cat end
  return categories
end

local byID
local function index()
  if byID then return byID end
  byID = {}
  for _, cat in ipairs(allCategories()) do
    for _, it in ipairs(cat.items) do
      byID[it.id] = { id = it.id, name = it.name, qty = it.qty, category = cat.name, buff = it.buff, group = it.group }
    end
  end
  return byID
end

-- ---------- world buffs ----------
function ns.IsBuff(id)
  local c = type(id) == "string" and index()[id]
  return c ~= nil and c ~= false and c.buff ~= nil
end

local fortuneSpell
local function isFortune(spellID)
  if not fortuneSpell then
    fortuneSpell = {}
    for _, b in ipairs(ns.WORLD_BUFFS or {}) do if b.fortune then fortuneSpell[b.spells[1]] = true end end
  end
  return fortuneSpell[spellID] == true
end

-- the stored values sit at fixed places in the Chronoboon aura; if Blizzard moves them, the stored
-- Sayge's Fortune spell ID (a number no time can be) shows by how much
local function boonShift(points)
  for i, v in ipairs(points) do
    if isFortune(v) then return i - ns.BOON_FORTUNE_SPELL end
  end
  return 0
end

function ns.BuffSpell(id)
  local c = index()[id]
  return c and c.buff and c.buff.spells[1]
end

-- "active" (on you), "booned" (stored in a Chronoboon Displacer) or nil
function ns.BuffState(id)
  local c = index()[id]
  local b = c and c.buff
  if not b then return nil end
  for _, spell in ipairs(b.spells) do
    if C_UnitAuras.GetPlayerAuraBySpellID(spell) then return "active" end
  end
  local boon = C_UnitAuras.GetPlayerAuraBySpellID(ns.BOON_AURA)
  local points = boon and boon.points
  if type(points) ~= "table" then return nil end
  local shift = boonShift(points)
  if b.fortune then
    local time = points[ns.BOON_FORTUNE_TIME + shift]
    if points[ns.BOON_FORTUNE_SPELL + shift] == b.spells[1] and (time == nil or time > 0) then return "booned" end
  else
    local time = points[b.boon + shift]
    if type(time) == "number" and time > 0 then return "booned" end
  end
  return nil
end

function ns.CatalogItem(id) return index()[id] end

-- items that count as one (ns.SAME_ITEM[variant] = plain item, from the catalog)
function ns.Canonical(id)
  return (ns.SAME_ITEM and ns.SAME_ITEM[id]) or id
end

local function count(id, includeBank)
  local n = C_Item.GetItemCount(id, includeBank) or 0
  for variant, plain in pairs(ns.SAME_ITEM or {}) do
    if plain == id then n = n + (C_Item.GetItemCount(variant, includeBank) or 0) end
  end
  return n
end

-- the client's name (any locale); the catalog's English name until the client has loaded the item
function ns.ItemName(id)
  if ns.IsBuff(id) then
    local c = index()[id]
    return C_Spell.GetSpellName(c.buff.spells[1]) or c.name
  end
  local c = index()[id]
  if c and c.group then return c.name end -- "any of these" entries keep their own name
  local name = C_Item.GetItemNameByID(id)
  if name then return name end
  C_Item.RequestLoadItemDataByID(id)
  return c and c.name or ("Item " .. id)
end

function ns.ItemIcon(id)
  if ns.IsBuff(id) then return C_Spell.GetSpellTexture(index()[id].buff.spells[1]) or QUESTION_MARK end
  return C_Item.GetItemIconByID(id) or QUESTION_MARK
end

-- rows (missing first, each group in list order), number missing, number of items on the list
function ns.CheckList(list)
  local short, done = {}, {}
  for _, it in ipairs(list.items) do
    if ns.IsBuff(it.id) then
      local state = ns.BuffState(it.id)
      local row = {
        id = it.id, name = ns.ItemName(it.id), icon = ns.ItemIcon(it.id), buff = true, state = state,
        need = 1, have = state and 1 or 0, bank = 0, ok = state ~= nil,
      }
      if row.ok then done[#done + 1] = row else short[#short + 1] = row end
    else
    local have = count(it.id)
    local withBank = math.max(have, count(it.id, true))
    -- gear you're wearing isn't in your bags but you have it
    local equipped = C_Item.IsEquippedItem(it.id) == true
    if equipped and have < 1 then have = 1 end
    local row = {
      id = it.id, name = ns.ItemName(it.id), icon = ns.ItemIcon(it.id), equipped = equipped,
      need = it.qty, have = have, bank = math.max(0, withBank - have), ok = have >= it.qty,
    }
    if row.ok then done[#done + 1] = row else short[#short + 1] = row end
    end
  end
  local missing = #short
  for _, r in ipairs(done) do short[#short + 1] = r end
  return short, missing, #list.items
end

-- rows grouped by catalog category in catalog order (items outside the catalog under "Other", last), each
-- group after a { header = name } entry; inside a group rows keep their order (missing first)
function ns.GroupByCategory(rows)
  local order, groups, names = {}, {}, {}
  for i, cat in ipairs(allCategories()) do order[cat.name] = i end
  for _, r in ipairs(rows) do
    local c = index()[r.id]
    local name = c and c.category or "Other"
    if not groups[name] then
      groups[name] = {}
      names[#names + 1] = name
    end
    local g = groups[name]
    g[#g + 1] = r
  end
  table.sort(names, function(a, b) return (order[a] or math.huge) < (order[b] or math.huge) end)
  local out = {}
  for _, name in ipairs(names) do
    out[#out + 1] = { header = name }
    for _, r in ipairs(groups[name]) do out[#out + 1] = r end
  end
  return out
end

function ns.Summary(missing, total)
  if total == 0 then return "Empty list" end
  if missing == 0 then return "All set" end
  return missing .. " missing"
end

-- catalog entries matching query (name or category, plain text, any case): { header = name } rows followed
-- by { item = entry } rows; an empty query lists everything
function ns.SearchCatalog(query)
  query = (query or ""):lower()
  local out = {}
  for _, cat in ipairs(allCategories()) do
    local catHit = query == "" or cat.name:lower():find(query, 1, true)
    local first = true
    for _, it in ipairs(cat.items) do
      if catHit or it.name:lower():find(query, 1, true) then
        if first then out[#out + 1] = { header = cat.name } first = false end
        out[#out + 1] = { item = index()[it.id] }
      end
    end
  end
  return out
end
