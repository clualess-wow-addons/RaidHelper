local addonName, ns = ...

-- Saved data, /rh, dropping items from your bags, and switching lists when you enter a raid.
local frame = CreateFrame("Frame", "RaidHelperCoreFrame")
local lastInstance, refreshQueued
local bankOpenedAt, lastBagUpdate = 0, 0
local QUIET, MAX_SETTLE = 0.5, 3 -- seconds

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffRaid Helper|r: " .. msg)
end
ns.Say = say

-- the item on the cursor (dragged from your bags) goes on the active list; returns true if added
function ns.AddFromCursor()
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not id then return false end
  ClearCursor()
  id = ns.Canonical(id)
  local c = ns.CatalogItem(id)
  local added = ns.Lists:Add(ns.Lists:Active(), id, c and c.qty or 1)
  if not added then say(ns.ItemName(id) .. " is already on your list.") end
  ns.Window:Refresh()
  return added
end

-- many item-info and bag events can arrive together: redraw once, a moment later
local function queueRefresh()
  if refreshQueued or not ns.Window:IsShown() then return end
  refreshQueued = true
  C_Timer.After(0.2, function()
    refreshQueued = false
    ns.Window:Refresh()
  end)
end

local function remind()
  local _, instanceType = GetInstanceInfo()
  if instanceType ~= "raid" then return end
  local list = ns.Lists:Active()
  local _, missing = ns.CheckList(list)
  if missing > 0 then
    say(("%d missing on your %s list. Type /rh to see what."):format(missing, list.name))
  end
end

local function onZone()
  local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
  if instanceID == lastInstance then return end
  lastInstance = instanceID
  local switched = ns.Lists:OnZone(instanceID)
  if switched then say(("using your %s list in %s."):format(switched.name, ns.RaidName(instanceID) or "this raid")) end
  ns.Window:Refresh()
  C_Timer.After(3, remind) -- bags are fully known a moment after loading
end

-- at the bank: when there's something to move, sync by itself (unless Auto is off) and open the window to
-- show the progress; the bank's items arrive a moment after it opens
local function onBank()
  if not ns.Bank:IsOpen() or ns.Bank.running then return end
  local take, store = ns.Bank:Preview(ns.Lists:Active())
  if take + store > 0 then
    if not ns.Window:IsShown() then ns.Window:Show("check") end
    if ns.db.autoSync ~= false then
      say(("at the bank: syncing (take %d, store %d)."):format(take, store))
      ns.Bank:Sync(ns.Lists:Active())
    else
      say(("at the bank: take %d, store %d. Click Sync to move them."):format(take, store))
    end
    ns.Window:Refresh()
  else
    ns.Window:Refresh()
  end
end

-- the game fills in the bank's contents over a moment after it opens: wait until bag and bank updates have
-- stopped for QUIET seconds (MAX_SETTLE at most) before syncing, so the plan uses the real stack counts
local function waitForBank()
  if not ns.Bank:IsOpen() then return end
  local now = GetTime()
  if now - lastBagUpdate >= QUIET or now - bankOpenedAt >= MAX_SETTLE then return onBank() end
  C_Timer.After(0.25, waitForBank)
end

local HELP = {
  "/rh: show what you're missing (again to close)",
  "/rh edit: pick consumables and amounts",
  "/rh list <name>: switch to another list",
  "/rh bank: at the bank, take what's missing and store what's above your amounts",
  "/rh reset: put the window back in the middle",
}

local function slash(msg)
  local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
  cmd = cmd:lower()
  if cmd == "" then
    ns.Window:Toggle("check")
  elseif cmd == "edit" then
    ns.Window:Show("edit")
  elseif cmd == "list" and rest ~= "" then
    if ns.Lists:SetActive(rest) then
      say("now using your " .. ns.Lists:Active().name .. " list.")
      ns.Window:Refresh()
    else
      say("no list named \"" .. rest .. "\".")
    end
  elseif cmd == "bank" then
    ns.Bank:Sync(ns.Lists:Active())
  elseif cmd == "reset" then
    ns.Window:ResetPosition()
    say("window position reset.")
  else
    for _, line in ipairs(HELP) do say(line) end
  end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" and arg1 == addonName then
    RaidHelperDB = type(RaidHelperDB) == "table" and RaidHelperDB or {}
    ns.db = RaidHelperDB
  elseif event == "PLAYER_LOGIN" then
    ns.Lists:Bind(ns.db, UnitName("player") .. " - " .. GetRealmName())
    SLASH_RAIDHELPER1, SLASH_RAIDHELPER2 = "/rh", "/raidhelper"
    SlashCmdList.RAIDHELPER = slash
    ns.Bank.onChange = function() ns.Window:Refresh() end
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "BAG_UPDATE_DELAYED",
      "GET_ITEM_INFO_RECEIVED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "UNIT_AURA", "UI_ERROR_MESSAGE", "BAG_UPDATE" }) do
      frame:RegisterEvent(e)
    end
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    onZone()
  elseif event == "UNIT_AURA" and arg1 ~= "player" then
    return
  elseif event == "UI_ERROR_MESSAGE" then
    -- (errorType, message); the reason a bank move was refused
    ns.Bank:OnUIError(type(arg2) == "string" and arg2 or arg1)
  elseif event == "BANKFRAME_OPENED" then
    bankOpenedAt, lastBagUpdate = GetTime(), GetTime()
    C_Timer.After(0.25, waitForBank)
  elseif event == "BAG_UPDATE" then
    lastBagUpdate = GetTime()
  elseif event == "BANKFRAME_CLOSED" then
    ns.Window:Refresh()
  else
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYERBANKSLOTS_CHANGED" then lastBagUpdate = GetTime() end
    queueRefresh()
  end
end)
