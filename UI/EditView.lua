local addonName, ns = ...

-- The edit view: your list on the left (quantity box, -/+ buttons, remove), the built-in catalog on the right
-- (search, click to add). Drag any item from your bags onto the left side to add it.
local UI = ns.UI
local COL_W, GAP = 300, 12
local LIST_ROWS, CATALOG_ROWS = 15, 14
local TITLE_H, SEARCH_H, DROP_H = 18, 20, 28
ns.EDIT_WIDTH = 2 * COL_W + GAP

local function refresh() ns.Window:Refresh() end

local function step()
  return IsShiftKeyDown and IsShiftKeyDown() and 5 or 1
end

-- ---------- your list ----------
-- An amount box remembers the item and list it was opened on, and writes only to that item (never adds one).
-- Empty text cancels; 0 means 1 (the x button removes).
local function commit(box)
  local id, list = box.editID, box.editList
  box.editID, box.editList = false, false
  if not id or not list or box:GetText() == "" then return end
  if ns.Lists:Qty(list, id) > 0 then ns.Lists:SetQty(list, id, math.max(1, box:GetNumber())) end
end

-- commit a focused amount box and let go of focus without a second commit
local function release(box)
  if not box:HasFocus() then return end
  box.applying = true
  commit(box)
  box:ClearFocus()
  box.applying = false
end

local function rowButton(row, label, onClick)
  return UI.Button(row, label, 16, 16, function(self)
    local r = self:GetParent()
    release(r.qty)
    onClick(ns.Lists:Active(), r.itemID)
    refresh()
  end)
end

local function createListRow(list)
  local row = CreateFrame("Frame", nil, list)
  row.itemID = false
  row.bg = UI.Tex(row, "BACKGROUND", 1, 1, 1, 0.04)
  row.bg:SetAllPoints()
  row.icon = UI.Icon(row, 16)
  row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
  row.remove = rowButton(row, "x", function(l, id) ns.Lists:Remove(l, id) end)
  row.remove:SetPoint("RIGHT", row, "RIGHT", -2, 0)
  row.remove.tooltip = "Remove from the list"
  row.plus = rowButton(row, "+", function(l, id) ns.Lists:SetQty(l, id, ns.Lists:Qty(l, id) + step()) end)
  row.plus:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
  row.qty = CreateFrame("EditBox", nil, row)
  row.qty:SetSize(30, 16)
  row.qty:SetPoint("RIGHT", row.plus, "LEFT", -2, 0)
  row.qty:SetAutoFocus(false)
  row.qty:SetNumeric(true)
  row.qty:SetMaxLetters(3)
  row.qty:SetFont(UI.FONT, 11, "")
  row.qty:SetJustifyH("CENTER")
  row.qty:SetTextColor(UI.TEXT[1], UI.TEXT[2], UI.TEXT[3], 1)
  row.qty.bg = UI.Tex(row.qty, "BACKGROUND", 0, 0, 0, 0.45)
  row.qty.bg:SetAllPoints()
  row.qty.editID, row.qty.editList, row.qty.applying = false, false, false
  row.qty:SetScript("OnEditFocusGained", function(box)
    box.editID, box.editList = box:GetParent().itemID, ns.Lists:Active()
    box:HighlightText()
  end)
  row.qty:SetScript("OnEnterPressed", function(box)
    release(box)
    refresh()
  end)
  row.qty:SetScript("OnEditFocusLost", function(box)
    if box.applying then return end
    commit(box)
    refresh()
  end)
  row.qty:SetScript("OnEscapePressed", function(box)
    box.editID, box.editList = false, false -- discard
    release(box)
    refresh()
  end)
  row.minus = rowButton(row, "-", function(l, id) ns.Lists:SetQty(l, id, math.max(1, ns.Lists:Qty(l, id) - step())) end)
  row.minus:SetPoint("RIGHT", row.qty, "LEFT", -2, 0)
  row.name = UI.Text(row, 12, UI.TEXT, "LEFT")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetPoint("RIGHT", row.minus, "LEFT", -6, 0)
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self) if self.itemID then UI.ShowTooltip(self, self.itemID) end end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)
  row:SetScript("OnMouseUp", function() ns.AddFromCursor() end)
  return row
end

local function fillListRow(row, it)
  local box = row.qty
  -- the row now shows another item (scroll, list switch): finish the edit on the old one first
  if box:HasFocus() and (box.editID ~= it.id or box.editList ~= ns.Lists:Active()) then release(box) end
  row.itemID = it.id
  row.icon:SetTexture(ns.ItemIcon(it.id))
  row.name:SetText(ns.ItemName(it.id))
  -- a world buff is there or not: no amount to set
  local buff = ns.IsBuff(it.id)
  row.minus:SetShown(not buff)
  box:SetShown(not buff)
  row.plus:SetShown(not buff)
  row.name:ClearAllPoints()
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetPoint("RIGHT", buff and row.remove or row.minus, "LEFT", -6, 0)
  if not box:HasFocus() then box:SetText(tostring(it.qty)) end
end

-- ---------- catalog ----------
local function createCatalogRow(list)
  local row = CreateFrame("Button", nil, list)
  row.item = false
  row.bg = UI.Tex(row, "BACKGROUND", 1, 1, 1, 0.04)
  row.bg:SetAllPoints()
  row.hover = UI.Tex(row, "BORDER", 1, 1, 1, 0.08)
  row.hover:SetAllPoints()
  row.hover:Hide()
  row.icon = UI.Icon(row, 16)
  row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
  row.right = UI.Text(row, 10, UI.GREY, "RIGHT")
  row.right:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row.name = UI.Text(row, 12, UI.TEXT, "LEFT")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
  row.header = UI.Text(row, 10, UI.GREY, "LEFT")
  row.header:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 2)
  row:SetScript("OnClick", function(self)
    local it = self.item
    if not it then return end
    ns.Lists:Add(ns.Lists:Active(), it.id, it.qty)
    refresh()
  end)
  row:SetScript("OnEnter", function(self)
    if not self.item then return end
    self.hover:Show()
    UI.ShowTooltip(self, self.item.id)
  end)
  row:SetScript("OnLeave", function(self) self.hover:Hide() GameTooltip:Hide() end)
  return row
end

local function fillCatalogRow(row, entry)
  local it = entry.item
  row.item = it or false
  row.bg:SetShown(it ~= nil)
  row.icon:SetShown(it ~= nil)
  row.name:SetShown(it ~= nil)
  row.right:SetShown(it ~= nil)
  row.header:SetShown(it == nil)
  if not it then
    row.header:SetText(string.upper(entry.header))
    return
  end
  row.icon:SetTexture(ns.ItemIcon(it.id))
  row.name:SetText(ns.ItemName(it.id))
  if ns.Lists:Qty(ns.Lists:Active(), it.id) > 0 then
    row.right:SetText("on list")
    row.right:SetTextColor(UI.GREEN[1], UI.GREEN[2], UI.GREEN[3], 1)
  else
    row.right:SetText(it.buff and "+" or ("+ " .. it.qty))
    row.right:SetTextColor(UI.GREY[1], UI.GREY[2], UI.GREY[3], 1)
  end
end

-- ---------- the view ----------
function ns.CreateEditView(parent)
  local view = CreateFrame("Frame", nil, parent)
  view:SetWidth(ns.EDIT_WIDTH)

  -- left: your list
  local left = CreateFrame("Frame", nil, view)
  left:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
  left:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
  left:SetWidth(COL_W)
  left:EnableMouse(true)
  left:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)
  left:SetScript("OnMouseUp", function() ns.AddFromCursor() end)
  view.left = left
  view.listTitle = UI.Text(left, 10, UI.GREY, "LEFT")
  view.listTitle:SetPoint("TOPLEFT", left, "TOPLEFT", 2, -4)
  view.list = UI.RowList(left, LIST_ROWS, createListRow, fillListRow)
  view.list:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -TITLE_H)
  view.list:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, -TITLE_H)
  view.list:SetHeight(view.list:HeightFor(LIST_ROWS))
  view.drop = CreateFrame("Button", nil, left)
  view.drop:SetHeight(DROP_H)
  view.drop:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 0, 0)
  view.drop:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -4, 0)
  UI.Tex(view.drop, "BACKGROUND", 1, 1, 1, 0.03):SetAllPoints()
  for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
    local line = UI.Tex(view.drop, "BORDER", 1, 1, 1, 0.12)
    line:SetHeight(1)
    line:SetPoint(edge[1], view.drop, edge[1], 0, 0)
    line:SetPoint(edge[2], view.drop, edge[2], 0, 0)
  end
  view.drop.label = UI.Text(view.drop, 11, UI.GREY, "CENTER")
  view.drop.label:SetPoint("CENTER", view.drop, "CENTER", 0, 0)
  view.drop.label:SetText("Drag an item from your bags here to add it")
  view.drop:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)
  view.drop:SetScript("OnClick", function() ns.AddFromCursor() end)

  -- right: the catalog
  local right = CreateFrame("Frame", nil, view)
  right:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 0)
  right:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
  right:SetWidth(COL_W)
  view.right = right
  local title = UI.Text(right, 10, UI.GREY, "LEFT")
  title:SetPoint("TOPLEFT", right, "TOPLEFT", 2, -4)
  title:SetText("ADD ITEMS")
  view.search = CreateFrame("EditBox", nil, right)
  view.search:SetHeight(SEARCH_H)
  view.search:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -TITLE_H)
  view.search:SetPoint("TOPRIGHT", right, "TOPRIGHT", -4, -TITLE_H)
  view.search:SetAutoFocus(false)
  view.search:SetFont(UI.FONT, 12, "")
  view.search:SetTextColor(UI.TEXT[1], UI.TEXT[2], UI.TEXT[3], 1)
  view.search:SetTextInsets(6, 6, 0, 0)
  UI.Tex(view.search, "BACKGROUND", 0, 0, 0, 0.45):SetAllPoints()
  view.search.hint = UI.Text(view.search, 11, UI.GREY, "LEFT")
  view.search.hint:SetPoint("LEFT", view.search, "LEFT", 6, 0)
  view.search.hint:SetText("Search")
  view.search:SetScript("OnTextChanged", function(box)
    box.hint:SetShown(box:GetText() == "")
    view.catalog.offset = 0
    view:Refresh()
  end)
  view.search:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
  view.search:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
  view.catalog = UI.RowList(right, CATALOG_ROWS, createCatalogRow, fillCatalogRow)
  view.catalog:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(TITLE_H + SEARCH_H + 6))
  view.catalog:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, -(TITLE_H + SEARCH_H + 6))
  view.catalog:SetHeight(view.catalog:HeightFor(CATALOG_ROWS))

  view:SetHeight(TITLE_H + view.list:HeightFor(LIST_ROWS) + 6 + DROP_H)

  function view:Refresh()
    local list = ns.Lists:Active()
    local n = #list.items
    self.listTitle:SetText("YOUR LIST  " .. (n == 1 and "1 item" or (n .. " items")))
    self.list:SetData(list.items)
    self.catalog:SetData(ns.SearchCatalog(self.search:GetText()))
  end

  return view
end
