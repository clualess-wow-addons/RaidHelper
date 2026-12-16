local addonName, ns = ...

-- The check view (/rh): one line per item on the active list, grouped under category headers in catalog
-- order, missing ones first in each group ("0/2" in red), with how many more sit in your bank.
local UI = ns.UI
local MAX_ROWS = 14
local SUMMARY_H, BAR_H = 26, 24

local function createRow(list)
  local row = CreateFrame("Frame", nil, list)
  row.itemID = false
  row.bg = UI.Tex(row, "BACKGROUND", 1, 1, 1, 0.04)
  row.bg:SetAllPoints()
  row.icon = UI.Icon(row, 16)
  row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
  row.count = UI.Text(row, 12, UI.TEXT, "RIGHT")
  row.count:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row.bank = UI.Text(row, 10, UI.GREY, "RIGHT")
  row.bank:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
  row.name = UI.Text(row, 12, UI.TEXT, "LEFT")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetPoint("RIGHT", row.bank, "LEFT", -6, 0)
  row.header = UI.Text(row, 10, UI.GREY, "LEFT")
  row.header:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 2)
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self) if self.itemID then UI.ShowTooltip(self, self.itemID) end end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)
  return row
end

local function fillRow(row, r)
  -- a category header: small grey caps, nothing else
  local isHeader = r.header ~= nil
  row.header:SetShown(isHeader)
  row.bg:SetShown(not isHeader)
  row.icon:SetShown(not isHeader)
  row.name:SetShown(not isHeader)
  row.count:SetShown(not isHeader)
  row.bank:SetShown(not isHeader)
  if isHeader then
    row.itemID = false
    row.header:SetText(string.upper(r.header))
    return
  end
  row.itemID = r.id
  row.icon:SetTexture(r.icon)
  row.name:SetText(r.name)
  local c = r.ok and UI.GREEN or UI.RED
  if r.buff then
    -- world buffs: on you, stored in a Chronoboon, or not there
    row.count:SetText(r.state == "active" and "Active" or (r.state == "booned" and "Booned" or "Missing"))
    if r.state == "booned" then c = UI.ACCENT end
  else
    row.count:SetText(r.have .. "/" .. r.need)
  end
  row.count:SetTextColor(c[1], c[2], c[3], 1)
  local n = r.ok and UI.GREY or UI.TEXT
  row.name:SetTextColor(n[1], n[2], n[3], 1)
  row.icon:SetDesaturated(r.ok)
  if r.equipped then
    row.bank:SetText("worn")
  elseif not r.ok and r.bank > 0 then
    row.bank:SetText("+" .. r.bank .. " in bank")
  else
    row.bank:SetText("")
  end
end

function ns.CreateCheckView(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.summary = UI.Text(view, 13, UI.TEXT, "LEFT")
  view.summary:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -6)
  -- hide what you already have enough of (remembered)
  view.missingOnly = UI.Checkbox(view, "Missing only", function(on)
    ns.db.missingOnly = on
    view:Refresh()
  end)
  view.missingOnly:SetPoint("TOPRIGHT", view, "TOPRIGHT", -2, -6)
  view.detail = UI.Text(view, 10, UI.GREY, "RIGHT")
  view.detail:SetPoint("RIGHT", view.missingOnly, "LEFT", -12, 0)
  -- at the bank: what a sync would move, and the button
  view.bank = CreateFrame("Frame", nil, view)
  view.bank:SetHeight(BAR_H)
  view.bank:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -SUMMARY_H)
  view.bank:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -SUMMARY_H)
  UI.Tex(view.bank, "BACKGROUND", 1, 1, 1, 0.04):SetAllPoints()
  -- progress while syncing: fills from the left as stacks land
  view.bank.fill = UI.Tex(view.bank, "BORDER", UI.ACCENT[1], UI.ACCENT[2], UI.ACCENT[3], 0.3)
  view.bank.fill:SetPoint("TOPLEFT", view.bank, "TOPLEFT", 0, 0)
  view.bank.fill:SetPoint("BOTTOMLEFT", view.bank, "BOTTOMLEFT", 0, 0)
  view.bank.fill.fraction = 0
  view.bank.fill:Hide()
  view.bank.title = UI.Text(view.bank, 10, UI.GREY, "LEFT")
  view.bank.title:SetPoint("LEFT", view.bank, "LEFT", 6, 0)
  view.bank.title:SetText("BANK")
  view.bank.sync = UI.Button(view.bank, "Sync", 60, 18, function() ns.Bank:Sync(ns.Lists:Active()) end, 11, true)
  view.bank.sync:SetPoint("RIGHT", view.bank, "RIGHT", -3, 0)
  view.bank.sync.tooltip = "Take what's missing from the bank, store what's above your amounts"
  -- sync by itself when the bank opens (on unless turned off; remembered)
  view.bank.auto = UI.Checkbox(view.bank, "Auto", function(on) ns.db.autoSync = on end)
  view.bank.auto:SetPoint("RIGHT", view.bank.sync, "LEFT", -8, 0)
  view.bank.text = UI.Text(view.bank, 11, UI.TEXT, "LEFT")
  view.bank.text:SetPoint("LEFT", view.bank.title, "RIGHT", 8, 0)
  view.bank.text:SetPoint("RIGHT", view.bank.auto, "LEFT", -6, 0)
  view.bank:Hide()
  view.list = UI.RowList(view, MAX_ROWS, createRow, fillRow)
  view.list:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -SUMMARY_H)
  view.list:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -SUMMARY_H)
  view.empty = UI.Text(view, 11, UI.GREY, "LEFT")
  view.empty:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -SUMMARY_H - 2)

  view:EnableMouse(true)
  view:SetScript("OnReceiveDrag", function() ns.AddFromCursor() end)

  function view:Refresh()
    local rows, missing, total = ns.CheckList(ns.Lists:Active())
    self.missing, self.total = missing, total
    self.summary:SetText(ns.Summary(missing, total))
    local c = total == 0 and UI.GREY or (missing == 0 and UI.GREEN or UI.RED)
    self.summary:SetTextColor(c[1], c[2], c[3], 1)
    self.detail:SetText(total == 1 and "1 item" or (total .. " items"))
    local missingOnly = ns.db.missingOnly == true
    self.missingOnly:SetChecked(missingOnly)
    if missingOnly then
      local short = {}
      for _, r in ipairs(rows) do if not r.ok then short[#short + 1] = r end end
      rows = short
    end
    local top = SUMMARY_H
    local atBank = ns.Bank ~= nil and ns.Bank:IsOpen()
    self.bank:SetShown(atBank)
    if atBank then
      top = top + BAR_H + 4
      self.bank.auto:SetChecked(ns.db.autoSync ~= false)
      local fill = self.bank.fill
      if ns.Bank.running then
        local done, total = ns.Bank:Progress()
        fill.fraction = total > 0 and math.min(1, done / total) or 0
        fill:SetWidth(math.max(1, (self.bank:GetWidth() or 0) * fill.fraction))
        fill:Show()
        self.bank.text:SetText(("Moving %d of %d"):format(done, total))
        self.bank.sync:SetLabel("Moving")
      else
        fill:Hide()
        local take, store, blocked = ns.Bank:Preview(ns.Lists:Active())
        if take + store > 0 then
          self.bank.text:SetText(("Take %d · Store %d"):format(take, store))
        else
          self.bank.text:SetText(blocked == "bags" and "Bags full" or (blocked == "bank" and "Bank full" or "Nothing to move"))
        end
        self.bank.sync:SetLabel("Sync")
      end
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -top)
    self.list:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -top)
    self.empty:ClearAllPoints()
    self.empty:SetPoint("TOPLEFT", self, "TOPLEFT", 2, -top - 2)
    local shown = self.list:SetData(ns.GroupByCategory(rows))
    self.list:SetHeight(self.list:HeightFor(shown))
    if total == 0 then
      self.empty:SetText("Click Edit to pick the consumables you want to carry.")
    else
      self.empty:SetText("Nothing missing.")
    end
    self.empty:SetShown(shown == 0)
    local body = shown == 0 and 18 or self.list:HeightFor(shown)
    self:SetHeight(top + body)
  end

  return view
end
