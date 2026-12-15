local addonName, ns = ...

-- The list picker in the header: switch lists, new / rename / copy / delete, and which raids switch to this list.
local L = ns.Lists

local function newList(name)
  local l, err = L:Create(name)
  if not l then return nil, err end
  L:SetActive(l.name)
  return true
end

local function copyList(src, name)
  local l, err = L:Copy(src, name)
  if not l then return nil, err end
  L:SetActive(l.name)
  return true
end

local function askCopy(src, from)
  ns.Window:Prompt({
    title = "Copy \"" .. src.name .. "\"" .. (from and (" from " .. from) or "") .. " as:",
    text = L:FreeName(src.name .. (from and "" or " copy")),
    okText = "Copy",
    onOK = function(name) return copyList(src, name) end,
  })
end

function ns.ShowListMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Lists")
    for _, l in ipairs(L:All()) do
      local name = l.name
      root:CreateRadio(name, function() return L:Active().name == name end, function()
        L:SetActive(name)
        ns.Window:Refresh()
      end)
    end
    root:CreateDivider()
    -- callbacks read the active list when clicked: a zone change can switch it while the menu is open
    root:CreateButton("New list", function()
      ns.Window:Prompt({ title = "Name of the new list:", okText = "Create", onOK = newList })
    end)
    root:CreateButton("Rename list", function()
      local active = L:Active()
      ns.Window:Prompt({
        title = "Rename \"" .. active.name .. "\" to:", text = active.name, okText = "Rename",
        onOK = function(name) return L:Rename(active, name) end,
      })
    end)
    local copy = root:CreateButton("Copy a list")
    for _, l in ipairs(L:All()) do
      copy:CreateButton(l.name, function() askCopy(l) end)
    end
    for _, key in ipairs(L:OtherCharacters()) do
      local who = key:match("^(.-) %- ") or key
      local sub = copy:CreateButton(who)
      for _, l in ipairs(L:ListsOf(key)) do
        sub:CreateButton(l.name, function() askCopy(l, who) end)
      end
    end
    root:CreateButton("Delete list", function()
      local active = L:Active()
      ns.Window:Prompt({
        title = "Delete \"" .. active.name .. "\"?", input = false, okText = "Delete",
        onOK = function() return L:Delete(active) end,
      })
    end)
    root:CreateDivider()
    local raids = root:CreateButton("Use this list in")
    for _, raid in ipairs(ns.RAIDS) do
      local id = raid.id
      raids:CreateCheckbox(raid.name, function() return L:Active().raids[id] == true end, function()
        local active = L:Active()
        L:SetRaid(active, id, not active.raids[id])
      end)
    end
  end)
end
