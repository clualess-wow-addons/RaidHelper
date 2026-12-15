-- Raid Helper's own flat dropdown (replaces the game's stock menu look)
local ns = F.load("UI/Style.lua", "UI/Dropdown.lua")
local UI = ns.UI
local owner = CreateFrame("Button", nil, UIParent)
local picked, flag, clicked = "a", false, 0

local function generator(_, root)
  root:CreateTitle("Lists")
  root:CreateRadio("Alpha", function() return picked == "a" end, function() picked = "a" end)
  root:CreateRadio("Beta", function() return picked == "b" end, function() picked = "b" end)
  root:CreateDivider()
  root:CreateButton("Do it", function() clicked = clicked + 1 end)
  local sub = root:CreateButton("More")
  sub:CreateButton("Inner", function() clicked = clicked + 10 end)
  local deeper = sub:CreateButton("Deeper")
  deeper:CreateButton("Deepest", function() clicked = clicked + 100 end)
  local opts = root:CreateButton("Options")
  opts:CreateCheckbox("Flag", function() return flag end, function() flag = not flag end)
end

local function rowFor(panel, text)
  for _, r in ipairs(panel.rows) do
    if r:IsShown() and r.text:GetText() == text then return r end
  end
end

UI.OpenMenu(owner, generator)
local p1 = UI.menuPanels[1]
check("opens", p1:IsShown(), true)
check("not the game's menu", F.menu, nil)
check("drawn below its button", select(2, p1:GetPoint()), owner)
check("above other windows", p1:GetFrameStrata(), "DIALOG")
check("description kept for inspection", UI.menuRoot.children[2].text, "Alpha")
check("title row in small caps", p1.rows[1].text:GetText(), "LISTS")
check("title row not clickable", p1.rows[1].clickable, false)
check("divider row", p1.rows[4].line:IsShown(), true)
check("selected radio marked", rowFor(p1, "Alpha").dot:IsShown(), true)
check("other radio not marked", rowFor(p1, "Beta").dot:IsShown(), false)
check("submenu rows show an arrow", rowFor(p1, "More").arrow:IsShown(), true)
check("plain rows have no arrow", rowFor(p1, "Do it").arrow:IsShown(), false)
check("catcher behind the menu closes it on an outside click", UI.menuCatcher:IsShown(), true)

-- hover highlights; hovering a submenu row opens it to the side, hovering another row closes it
local more = rowFor(p1, "More")
F.run(more, "OnEnter")
check("hover highlight", more.hover:IsShown(), true)
local p2 = UI.menuPanels[2]
check("submenu opens on hover", p2:IsShown(), true)
check("submenu beside its row", select(2, p2:GetPoint()), more)
F.run(more, "OnLeave")
check("highlight off", more.hover:IsShown(), false)
F.run(rowFor(p2, "Deeper"), "OnEnter")
check("third level opens", UI.menuPanels[3]:IsShown(), true)
F.run(rowFor(p2, "Inner"), "OnEnter")
check("hovering a plain row closes deeper levels", UI.menuPanels[3]:IsShown(), false)
F.run(rowFor(p1, "Do it"), "OnEnter")
check("hovering the top level closes the submenu", p2:IsShown(), false)

-- radio: picks and closes
F.run(rowFor(p1, "Beta"), "OnClick")
check("radio picked", picked, "b")
check("menu closed after a pick", p1:IsShown(), false)
check("catcher gone", UI.menuCatcher:IsShown(), false)

-- a nested button runs and closes everything
UI.OpenMenu(owner, generator)
check("reopened with the new choice", rowFor(p1, "Beta").dot:IsShown(), true)
F.run(rowFor(p1, "More"), "OnEnter")
F.run(rowFor(UI.menuPanels[2], "Inner"), "OnClick")
check("nested button ran", clicked, 10)
check("all levels closed", p1:IsShown() or UI.menuPanels[2]:IsShown(), false)

-- clicking a submenu row opens it instead of closing
UI.OpenMenu(owner, generator)
F.run(rowFor(p1, "Options"), "OnClick")
check("submenu row click opens it", UI.menuPanels[2]:IsShown(), true)
check("menu stays open", p1:IsShown(), true)

-- checkbox: toggles and stays open, mark follows
local flagRow = rowFor(UI.menuPanels[2], "Flag")
check("checkbox off", flagRow.check:IsShown(), false)
F.run(flagRow, "OnClick")
check("checkbox toggled", flag, true)
check("checkbox menu stays open", UI.menuPanels[2]:IsShown(), true)
check("check mark shown", flagRow.check:IsShown(), true)

-- outside click closes; the button toggles
F.run(UI.menuCatcher, "OnMouseDown")
check("outside click closes", p1:IsShown(), false)
UI.OpenMenu(owner, generator)
UI.OpenMenu(owner, generator)
check("same button again closes it", p1:IsShown(), false)
UI.OpenMenu(owner, generator)
UI.CloseMenu()
check("CloseMenu closes", p1:IsShown(), false)

-- rows are reused: reopening makes no new frames
UI.OpenMenu(owner, generator)
UI.CloseMenu()
local frames = F.world.frames
UI.OpenMenu(owner, generator)
check("reopening reuses rows", F.world.frames, frames)
UI.CloseMenu()
