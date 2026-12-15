local addonName, ns = ...

-- Counting what you carry against a list, item names and icons, and searching the built-in catalog.
local QUESTION_MARK = 134400

local byID
local function index()
  if byID then return byID end
  byID = {}
  for _, cat in ipairs(ns.CATALOG or {}) do
    for _, it in ipairs(cat.items) do
      byID[it.id] = { id = it.id, name = it.name, qty = it.qty, category = cat.name }
    end
  end
  return byID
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
  local name = C_Item.GetItemNameByID(id)
  if name then return name end
  C_Item.RequestLoadItemDataByID(id)
  local c = index()[id]
  return c and c.name or ("Item " .. id)
end

function ns.ItemIcon(id)
  return C_Item.GetItemIconByID(id) or QUESTION_MARK
end

-- rows (missing first, each group in list order), number missing, number of items on the list
function ns.CheckList(list)
  local short, done = {}, {}
  for _, it in ipairs(list.items) do
    local have = count(it.id)
    local withBank = math.max(have, count(it.id, true))
    local row = {
      id = it.id, name = ns.ItemName(it.id), icon = ns.ItemIcon(it.id),
      need = it.qty, have = have, bank = math.max(0, withBank - have), ok = have >= it.qty,
    }
    if row.ok then done[#done + 1] = row else short[#short + 1] = row end
  end
  local missing = #short
  for _, r in ipairs(done) do short[#short + 1] = r end
  return short, missing, #list.items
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
  for _, cat in ipairs(ns.CATALOG or {}) do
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
