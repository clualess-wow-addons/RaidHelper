local addonName, ns = ...

-- A flat dropdown menu in Raid Helper's own style, used instead of the game's stock menu look.
-- Same building calls as MenuUtil: UI.OpenMenu(owner, function(owner, root) root:CreateRadio(...) end) with
-- CreateTitle(text), CreateRadio(text, isSelected, setSelected), CreateCheckbox(text, isSelected, toggle),
-- CreateButton(text, onClick) (a button with children is a submenu) and CreateDivider().
local UI = ns.UI
local ROW_H, TITLE_H, DIVIDER_H, PAD, MIN_W = 20, 18, 7, 4, 150
local ACCENT = { 0.35, 0.7, 1 }
UI.menuPanels = {}

-- ---------- the description ----------
local Node = {}
Node.__index = Node
local function newNode(kind, text, a, b)
  return setmetatable({ kind = kind, text = text, a = a, b = b, children = {} }, Node)
end
local function add(self, kind, text, a, b)
  local child = newNode(kind, text, a, b)
  self.children[#self.children + 1] = child
  return child
end
function Node:CreateTitle(text) return add(self, "Title", text) end
function Node:CreateRadio(text, isSelected, setSelected) return add(self, "Radio", text, isSelected, setSelected) end
function Node:CreateCheckbox(text, isSelected, toggle) return add(self, "Checkbox", text, isSelected, toggle) end
function Node:CreateButton(text, onClick) return add(self, "Button", text, onClick) end
function Node:CreateDivider() return add(self, "Divider") end

-- ---------- drawing ----------
local showLevel

local function hideFrom(level)
  for i = level, #UI.menuPanels do UI.menuPanels[i]:Hide() end
end

function UI.CloseMenu()
  hideFrom(1)
  if UI.menuCatcher then UI.menuCatcher:Hide() end
  UI.menuOwner = nil
end

local function marks(row)
  local n = row.node
  local on = (n.kind == "Radio" or n.kind == "Checkbox") and n.a and n.a() == true
  row.dot:SetShown(n.kind == "Radio" and on)
  row.check:SetShown(n.kind == "Checkbox" and on)
end

local function createRow(panel, level)
  local row = CreateFrame("Button", nil, panel)
  row.level, row.node, row.clickable, row.h = level, false, false, ROW_H
  row.hover = UI.Tex(row, "BACKGROUND", 1, 1, 1, 0.08)
  row.hover:SetAllPoints()
  row.hover:Hide()
  row.text = UI.Text(row, 12, UI.TEXT, "LEFT")
  row.arrow = UI.Text(row, 11, UI.GREY, "RIGHT")
  row.arrow:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row.arrow:SetText(">")
  row.line = UI.Tex(row, "ARTWORK", 1, 1, 1, 0.1)
  row.line:SetHeight(1)
  row.line:SetPoint("LEFT", row, "LEFT", 4, 0)
  row.line:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  -- radio: a ring with a dot; checkbox: a box with a fill
  row.ring = UI.Tex(row, "ARTWORK", 1, 1, 1, 0.22)
  row.ring:SetSize(9, 9)
  row.ring:SetPoint("LEFT", row, "LEFT", 7, 0)
  row.dot = UI.Tex(row, "OVERLAY", ACCENT[1], ACCENT[2], ACCENT[3], 1)
  row.dot:SetSize(5, 5)
  row.dot:SetPoint("CENTER", row.ring, "CENTER", 0, 0)
  row.box = UI.Tex(row, "ARTWORK", 1, 1, 1, 0.22)
  row.box:SetSize(10, 10)
  row.box:SetPoint("LEFT", row, "LEFT", 7, 0)
  row.check = UI.Tex(row, "OVERLAY", ACCENT[1], ACCENT[2], ACCENT[3], 1)
  row.check:SetSize(6, 6)
  row.check:SetPoint("CENTER", row.box, "CENTER", 0, 0)

  row:SetScript("OnEnter", function(self)
    if not self.clickable then return end
    self.hover:Show()
    if #self.node.children > 0 then showLevel(self.level + 1, self.node, self) else hideFrom(self.level + 1) end
  end)
  row:SetScript("OnLeave", function(self) self.hover:Hide() end)
  row:SetScript("OnClick", function(self)
    if not self.clickable then return end
    local n = self.node
    if n.kind == "Checkbox" then
      if n.b then n.b() end
      for _, r in ipairs(panel.rows) do if r:IsShown() and r.node then marks(r) end end
    elseif #n.children > 0 then
      showLevel(self.level + 1, n, self)
    else
      UI.CloseMenu()
      local fn = n.kind == "Radio" and n.b or n.a
      if fn then fn() end
    end
  end)
  return row
end

local function fillRow(row, n)
  row.node = n
  local kind = n.kind
  local item = kind == "Radio" or kind == "Checkbox" or kind == "Button"
  row.clickable = item
  row.h = kind == "Title" and TITLE_H or (kind == "Divider" and DIVIDER_H or ROW_H)
  row:SetHeight(row.h)
  row.hover:Hide()
  row.line:SetShown(kind == "Divider")
  row.ring:SetShown(kind == "Radio")
  row.box:SetShown(kind == "Checkbox")
  row.arrow:SetShown(kind == "Button" and #n.children > 0)
  row.text:ClearAllPoints()
  if kind == "Title" then
    row.text:SetFont(UI.FONT, 10, "")
    row.text:SetTextColor(UI.GREY[1], UI.GREY[2], UI.GREY[3], 1)
    row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.text:SetText(string.upper(n.text or ""))
  elseif item then
    row.text:SetFont(UI.FONT, 12, "")
    row.text:SetTextColor(UI.TEXT[1], UI.TEXT[2], UI.TEXT[3], 1)
    row.text:SetPoint("LEFT", row, "LEFT", 22, 0)
    row.text:SetText(n.text or "")
  else
    row.text:SetText("")
  end
  marks(row)
end

local function panel(level)
  local p = UI.menuPanels[level]
  if p then return p end
  p = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  p:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
  p:SetBackdropColor(0.09, 0.10, 0.12, 0.98)
  p:SetBackdropBorderColor(1, 1, 1, 0.1)
  p:SetFrameStrata("DIALOG")
  p:SetFrameLevel(10 + level * 10)
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  p.rows = {}
  p:Hide()
  UI.menuPanels[level] = p
  return p
end

showLevel = function(level, node, anchor)
  local p = panel(level)
  local y, width = -PAD, MIN_W
  for i, child in ipairs(node.children) do
    local row = p.rows[i]
    if not row then row = createRow(p, level) p.rows[i] = row end
    fillRow(row, child)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, y)
    row:SetPoint("TOPRIGHT", p, "TOPRIGHT", -PAD, y)
    row:Show()
    y = y - row.h
    width = math.max(width, (row.text:GetStringWidth() or 0) + 50)
  end
  for i = #node.children + 1, #p.rows do p.rows[i]:Hide() end
  p:SetSize(width, -y + PAD)
  p:ClearAllPoints()
  if level == 1 then
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  else
    p:SetPoint("TOPLEFT", anchor, "TOPRIGHT", PAD + 2, PAD)
  end
  p:Show()
  hideFrom(level + 1)
end

-- a click anywhere outside the menu closes it (and doesn't reach what's underneath)
local function catcher()
  if UI.menuCatcher then return UI.menuCatcher end
  local c = CreateFrame("Frame", nil, UIParent)
  c:SetAllPoints(UIParent)
  c:SetFrameStrata("DIALOG")
  c:SetFrameLevel(1)
  c:EnableMouse(true)
  c:SetScript("OnMouseDown", function() UI.CloseMenu() end)
  c:Hide()
  UI.menuCatcher = c
  return c
end

-- opens the menu under owner; opening it again from the same owner closes it
function UI.OpenMenu(owner, generator)
  local open = UI.menuPanels[1] and UI.menuPanels[1]:IsShown()
  if open and UI.menuOwner == owner then UI.CloseMenu() return end
  UI.CloseMenu()
  local root = newNode("Root")
  generator(owner, root)
  UI.menuRoot, UI.menuOwner = root, owner
  catcher():Show()
  showLevel(1, root, owner)
end
