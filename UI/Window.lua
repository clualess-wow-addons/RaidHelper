local addonName, ns = ...

-- The Raid Helper window: header (title, list picker, Edit/Done, close) above the check or the edit view.
-- Pinned by its top-left corner so it grows downward; Escape closes it.
local UI = ns.UI
local Window = {}
ns.Window = Window

local CHECK_W = 300
local DEFAULT_POS = { "TOPLEFT", "CENTER", -150, 220 }

local function header(w)
  local h = CreateFrame("Frame", nil, w)
  h:SetHeight(UI.HEADER_H)
  h:SetPoint("TOPLEFT", w, "TOPLEFT", 1, -1)
  h:SetPoint("TOPRIGHT", w, "TOPRIGHT", -1, -1)
  UI.Tex(h, "BACKGROUND", 1, 1, 1, 0.03):SetAllPoints()
  local line = UI.Tex(h, "BORDER", 1, 1, 1, 0.06)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
  line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)

  h.title = UI.Text(h, 10, UI.TEXT, "LEFT")
  h.title:SetPoint("LEFT", h, "LEFT", 8, 0)
  h.title:SetText("RAID HELPER")

  -- the active list; click for the list menu
  h.list = UI.Button(h, "", 110, 16, function(self) ns.ShowListMenu(self) end, 11)
  h.list:SetPoint("LEFT", h.title, "RIGHT", 8, 0)
  h.list.label:ClearAllPoints()
  h.list.label:SetPoint("LEFT", h.list, "LEFT", 6, 0)
  h.list.label:SetPoint("RIGHT", h.list, "RIGHT", -16, 0)
  h.list.label:SetJustifyH("LEFT")
  h.list.arrow = h.list:CreateTexture(nil, "ARTWORK")
  h.list.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  h.list.arrow:SetSize(10, 10)
  h.list.arrow:SetPoint("RIGHT", h.list, "RIGHT", -4, -2)
  h.list.tooltip = "Switch, add, copy or delete lists"

  h.close = UI.Button(h, "x", 16, 16, function() Window:Hide() end)
  h.close:SetPoint("RIGHT", h, "RIGHT", -4, 0)
  h.close.tooltip = "Close (Esc)"
  h.mode = UI.Button(h, "Edit", 40, 16, function()
    Window:SetMode(Window.mode == "edit" and "check" or "edit")
  end)
  h.mode:SetPoint("RIGHT", h.close, "LEFT", -4, 0)

  h:EnableMouse(true)
  h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() w:StartMoving() end)
  h:SetScript("OnDragStop", function()
    w:StopMovingOrSizing()
    w:SetUserPlaced(false)
    Window:SavePosition()
  end)
  return h
end

-- a small question over the body: a name to type in, or a yes/no; onOK(text) returns true, or nil and a reason
local function prompt(w)
  local p = CreateFrame("Frame", nil, w)
  p.opts = false
  p:SetPoint("TOPLEFT", w, "TOPLEFT", 1, -(UI.HEADER_H + 1))
  p:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -1, 1)
  p:SetFrameLevel(w:GetFrameLevel() + 20)
  p:EnableMouse(true)
  UI.Tex(p, "BACKGROUND", 0.07, 0.08, 0.10, 0.97):SetAllPoints()
  p.title = UI.Text(p, 12, UI.TEXT, "LEFT")
  p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -12)
  p.title:SetPoint("RIGHT", p, "RIGHT", -10, 0)
  p.input = CreateFrame("EditBox", nil, p)
  p.input:SetSize(220, 20)
  p.input:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -8)
  p.input:SetAutoFocus(false)
  p.input:SetMaxLetters(ns.Lists.MAX_NAME)
  p.input:SetFont(UI.FONT, 12, "")
  p.input:SetTextColor(UI.TEXT[1], UI.TEXT[2], UI.TEXT[3], 1)
  p.input:SetTextInsets(6, 6, 0, 0)
  UI.Tex(p.input, "BACKGROUND", 0, 0, 0, 0.45):SetAllPoints()
  p.error = UI.Text(p, 10, UI.RED, "LEFT")
  p.ok = UI.Button(p, "OK", 70, 18, function() p:Accept() end)
  p.cancel = UI.Button(p, "Cancel", 70, 18, function() p:Hide() end)
  p.input:SetScript("OnEnterPressed", function() p:Accept() end)
  p.input:SetScript("OnEscapePressed", function() p:Hide() end)

  function p:Ask(opts)
    self.opts = opts
    self.title:SetText(opts.title)
    self.input:SetShown(opts.input ~= false)
    self.input:SetText(opts.text or "")
    self.error:SetText("")
    self.ok:SetLabel(opts.okText or "OK")
    local below = opts.input ~= false and self.input or self.title
    self.error:ClearAllPoints()
    self.error:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -6)
    self.error:SetPoint("RIGHT", self, "RIGHT", -10, 0)
    self.ok:ClearAllPoints()
    self.ok:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -24)
    self.cancel:ClearAllPoints()
    self.cancel:SetPoint("LEFT", self.ok, "RIGHT", 6, 0)
    self:Show()
    if opts.input ~= false then
      self.input:SetFocus()
      self.input:HighlightText()
    else
      local focus = GetCurrentKeyBoardFocus()
      if focus then focus:ClearFocus() end -- keys mustn't go to a box hidden behind the prompt
    end
  end

  function p:Accept()
    local ok, err = self.opts.onOK(self.input:GetText())
    if ok then
      self:Hide()
      Window:Refresh()
    else
      self.error:SetText(err or "")
    end
  end

  p:SetScript("OnHide", function(self) self.input:ClearFocus() end)
  p:Hide()
  return p
end

function Window:Create()
  if self.frame then return self.frame end
  local w = CreateFrame("Frame", "RaidHelperWindow", UIParent, "BackdropTemplate")
  w:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
  w:SetBackdropColor(0.07, 0.08, 0.10, 0.92)
  w:SetBackdropBorderColor(1, 1, 1, 0.08)
  w:SetMovable(true)
  w:SetClampedToScreen(true)
  w:SetFrameStrata("MEDIUM")
  w:SetToplevel(true)
  -- the whole window takes clicks and dropped items, so nothing falls through to the world (or to the
  -- "destroy this item?" prompt when you let go of a dragged item over an empty spot)
  w:EnableMouse(true)
  w:SetScript("OnHide", function() ns.UI.CloseMenu() end)
  w:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)
  w:SetScript("OnMouseUp", function() ns.AddFromCursor() end)
  w:Hide()
  UISpecialFrames[#UISpecialFrames + 1] = "RaidHelperWindow"
  self.frame = w
  w.header = header(w)
  w.body = CreateFrame("Frame", nil, w)
  w.body:SetPoint("TOPLEFT", w, "TOPLEFT", 1 + UI.PAD, -(1 + UI.HEADER_H + 2))
  w.body:SetPoint("TOPRIGHT", w, "TOPRIGHT", -(1 + UI.PAD), -(1 + UI.HEADER_H + 2))
  w.check = ns.CreateCheckView(w.body)
  w.check:SetPoint("TOPLEFT", w.body, "TOPLEFT", 0, 0)
  w.check:SetPoint("TOPRIGHT", w.body, "TOPRIGHT", 0, 0)
  w.edit = ns.CreateEditView(w.body)
  w.edit:SetPoint("TOPLEFT", w.body, "TOPLEFT", 0, 0)
  w.prompt = prompt(w)
  self.mode = "check"
  self:RestorePosition()
  return w
end

function Window:IsShown() return self.frame ~= nil and self.frame:IsShown() end

function Window:Show(mode)
  local w = self:Create()
  w:Show()
  self:SetMode(mode or "check")
end

function Window:Hide()
  if self.frame then self.frame:Hide() end
end

function Window:Toggle(mode)
  if self:IsShown() and (mode == nil or mode == self.mode) then self:Hide() else self:Show(mode) end
end

function Window:SetMode(mode)
  local w = self:Create()
  self.mode = mode
  w.prompt:Hide()
  w.check:SetShown(mode == "check")
  w.edit:SetShown(mode == "edit")
  w.header.mode:SetLabel(mode == "edit" and "Done" or "Edit")
  self:Refresh()
end

function Window:Prompt(opts)
  self:Create().prompt:Ask(opts)
end

-- redraws the visible view and fits the window around it
function Window:Refresh()
  local w = self.frame
  if not w or not w:IsShown() then return end
  w.header.list:SetLabel(ns.Lists:Active().name)
  local view, width = w.check, CHECK_W
  if self.mode == "edit" then view, width = w.edit, ns.EDIT_WIDTH + 2 * UI.PAD + 2 end
  view:Refresh()
  local height = math.max(view:GetHeight(), self.mode == "check" and 120 or 0)
  w.body:SetHeight(height)
  w:SetSize(width, 1 + UI.HEADER_H + 2 + height + UI.PAD + 1)
end

-- ---------- position ----------
function Window:SavePosition()
  local w = self.frame
  local left, top = w:GetLeft(), w:GetTop()
  if not (left and top) then return end
  w:ClearAllPoints()
  w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  ns.db.position = { "TOPLEFT", "BOTTOMLEFT", left, top }
end

function Window:RestorePosition()
  local p = ns.db.position or DEFAULT_POS
  local w = self.frame
  w:ClearAllPoints()
  w:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

function Window:ResetPosition()
  ns.db.position = nil
  if self.frame then self:RestorePosition() end
end
