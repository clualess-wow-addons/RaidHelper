local addonName, ns = ...

-- Shared look (same dark, flat style as CombatPulse) and small widgets: text, flat buttons, a scrolling row list.
local UI = {}
ns.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE
UI.FONT = STANDARD_TEXT_FONT
UI.ROW_H, UI.ROW_GAP, UI.HEADER_H, UI.PAD = 18, 2, 24, 6
UI.RED = { 1, 0.35, 0.35 }
UI.GREEN = { 0.4, 0.85, 0.45 }
UI.GREY = { 0.6, 0.62, 0.66 }
UI.TEXT = { 0.91, 0.91, 0.92 }

function UI.Text(parent, size, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(UI.FONT, size, "")
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
  local c = color or UI.TEXT
  fs:SetTextColor(c[1], c[2], c[3], 1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

function UI.Tex(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer)
  t:SetTexture(WHITE)
  t:SetVertexColor(r, g, b, a)
  return t
end

UI.ACCENT = { 0.35, 0.7, 1 }

-- a 1 px frame around f; border:SetColor(r, g, b, a) recolors it (border.color keeps the last color)
function UI.Border(f, r, g, b, a)
  local border = { lines = {} }
  for i, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
    { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(WHITE)
    t:SetPoint(edge[1], f, edge[1], 0, 0)
    t:SetPoint(edge[2], f, edge[2], 0, 0)
    if edge[3] then t:SetHeight(1) else t:SetWidth(1) end
    border.lines[i] = t
  end
  function border:SetColor(cr, cg, cb, ca)
    self.color = { cr, cg, cb, ca }
    for _, t in ipairs(self.lines) do t:SetVertexColor(cr, cg, cb, ca) end
  end
  border:SetColor(r, g, b, a)
  return border
end

-- flat text button: dark plate, lighter on hover; primary = the accent-filled main action.
-- onClick(button, mouseButton)
function UI.Button(parent, label, width, height, onClick, size, primary)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height)
  b.primary = primary == true
  if primary then
    b.bg = UI.Tex(b, "BACKGROUND", 0.2, 0.45, 0.75, 0.95)
  else
    b.bg = UI.Tex(b, "BACKGROUND", 1, 1, 1, 0.06)
  end
  b.bg:SetAllPoints()
  b.hover = UI.Tex(b, "BORDER", 1, 1, 1, 0.1)
  b.hover:SetAllPoints()
  b.hover:Hide()
  b.label = UI.Text(b, size or 10, UI.TEXT, "CENTER")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(label)
  b:SetScript("OnEnter", function(self) self.hover:Show() if self.tooltip then UI.ShowTooltip(self, self.tooltip) end end)
  b:SetScript("OnLeave", function(self) self.hover:Hide() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button) onClick(self, button) end)
  function b:SetLabel(text) self.label:SetText(text) end
  return b
end

function UI.ShowTooltip(owner, textOrItem)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if ns.IsBuff and ns.IsBuff(textOrItem) then
    GameTooltip:SetSpellByID(ns.BuffSpell(textOrItem))
  elseif type(textOrItem) == "number" then
    GameTooltip:SetHyperlink("item:" .. textOrItem)
  else
    GameTooltip:SetText(textOrItem)
  end
  GameTooltip:Show()
end

-- a small flat checkbox with a label; onToggle(checked) runs on click. SetChecked(on) sets it quietly.
function UI.Checkbox(parent, label, onToggle)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(16)
  b.checked = false
  b.box = CreateFrame("Frame", nil, b)
  b.box:SetSize(12, 12)
  b.box:SetPoint("LEFT", b, "LEFT", 0, 0)
  UI.Tex(b.box, "BACKGROUND", 0.04, 0.045, 0.055, 1):SetAllPoints()
  b.border = UI.Border(b.box, 1, 1, 1, 0.22)
  b.mark = UI.Tex(b.box, "ARTWORK", UI.ACCENT[1], UI.ACCENT[2], UI.ACCENT[3], 1)
  b.mark:SetSize(6, 6)
  b.mark:SetPoint("CENTER", b.box, "CENTER", 0, 0)
  b.mark:Hide()
  b.label = UI.Text(b, 10, UI.GREY, "LEFT")
  b.label:SetPoint("LEFT", b.box, "RIGHT", 5, 0)
  b.label:SetText(label)
  b:SetWidth(12 + 5 + (b.label:GetStringWidth() or 60))
  function b:SetChecked(on)
    self.checked = on == true
    self.mark:SetShown(self.checked)
  end
  b:SetScript("OnEnter", function(self) self.border:SetColor(UI.ACCENT[1], UI.ACCENT[2], UI.ACCENT[3], 0.8) end)
  b:SetScript("OnLeave", function(self) self.border:SetColor(1, 1, 1, 0.22) end)
  b:SetScript("OnClick", function(self)
    self:SetChecked(not self.checked)
    onToggle(self.checked)
  end)
  return b
end

-- an item icon with the default zoom (crops the icon border)
function UI.Icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size)
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return t
end

-- Rows of data[i], at most maxRows on screen; the mouse wheel scrolls the rest (thin marker on the right).
-- createRow(list) makes a row frame, fillRow(row, entry) draws one entry.
function UI.RowList(parent, maxRows, createRow, fillRow)
  local list = CreateFrame("Frame", nil, parent)
  list.rows, list.data, list.offset, list.maxRows = {}, {}, 0, maxRows
  list.thumb = UI.Tex(list, "OVERLAY", 1, 1, 1, 0.3)
  list.thumb:SetWidth(2)
  list.thumb:Hide()

  local step = UI.ROW_H + UI.ROW_GAP
  function list:HeightFor(n)
    n = math.max(n, 1)
    return n * UI.ROW_H + (n - 1) * UI.ROW_GAP
  end

  function list:Redraw()
    local data = self.data
    self.offset = math.max(0, math.min(self.offset, #data - self.maxRows))
    local n = math.min(#data, self.maxRows)
    for i = 1, n do
      local row = self.rows[i]
      if not row then
        row = createRow(self)
        row:SetHeight(UI.ROW_H)
        self.rows[i] = row
      end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(i - 1) * step)
      row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -4, -(i - 1) * step)
      fillRow(row, data[self.offset + i])
      row:Show()
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    local track = self:HeightFor(n)
    if #data > n then
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -track * self.offset / #data)
      self.thumb:SetHeight(math.max(6, track * n / #data))
      self.thumb:Show()
    else
      self.thumb:Hide()
    end
    return n
  end

  function list:SetData(data)
    self.data = data
    return self:Redraw()
  end

  function list:Scroll(rows)
    local offset = math.max(0, math.min(self.offset + rows, #self.data - self.maxRows))
    if offset == self.offset then return end
    self.offset = offset
    self:Redraw()
  end

  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta) end)
  return list
end
