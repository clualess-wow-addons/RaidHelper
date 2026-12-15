local addonName, ns = ...

-- Classic Era raids by instance ID (the 8th value of GetInstanceInfo()), in release order.
ns.RAIDS = {
  { id = 409, name = "Molten Core" },
  { id = 249, name = "Onyxia's Lair" },
  { id = 469, name = "Blackwing Lair" },
  { id = 309, name = "Zul'Gurub" },
  { id = 509, name = "Ruins of Ahn'Qiraj" },
  { id = 531, name = "Temple of Ahn'Qiraj" },
  { id = 533, name = "Naxxramas" },
}

function ns.RaidName(id)
  for _, r in ipairs(ns.RAIDS) do if r.id == id then return r.name end end
end
