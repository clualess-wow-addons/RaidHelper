local addonName, ns = ...

-- Gear for raid mechanics: key items, then frost resistance gear for Sapphiron (Naxxramas).
-- Resistance gear is level 50 and up; level = the item's required level (none shown when it has none).
ns.KEY_ITEMS = { name = "Key items", items = {
  { id = 15138, name = "Onyxia Scale Cloak", qty = 1 },
  -- any color counts (the Black one also works outside Ahn'Qiraj)
  { id = 21218, name = "Qiraji Resonating Crystal (any color)", qty = 1, group = true },
  { id = 16309, name = "Drakefire Amulet", qty = 1 },
  { id = 19183, name = "Hourglass Sand", qty = 5 }, -- cures Brood Affliction: Bronze (Chromaggus, BWL)
  { id = 17333, name = "Aqual Quintessence", qty = 1 },
  { id = 22754, name = "Eternal Quintessence", qty = 1 },
  { id = 19130, name = "Cold Snap", qty = 1 },
  { id = 18483, name = "Mana Channeling Wand", qty = 1 },
  { id = 13534, name = "Banshee Finger", qty = 1 },
  { id = 13952, name = "Iceblade Hacker", qty = 1 },
  -- more frost wands and frost-proc weapons for Viscidus (vanilla items; Wowhead also tags them for SoD)
  { id = 10572, name = "Freezing Shard", qty = 1 },
  { id = 9489, name = "Gyromatic Icemaker", qty = 1 },
  { id = 5756, name = "Sliverblade", qty = 1 },
  { id = 10761, name = "Coldrage Dagger", qty = 1 },
  { id = 7730, name = "Cobalt Crusher", qty = 1 },
} }
ns.GEAR = {
  { name = "Frost resistance: cloth", items = {
    { id = 23032, name = "Glacial Headdress", qty = 1, level = 60 },
    { id = 22968, name = "Glacial Mantle", qty = 1 },
    { id = 22652, name = "Glacial Vest", qty = 1, level = 60 },
    { id = 12609, name = "Polychromatic Visionwrap", qty = 1, level = 56 },
    { id = 13535, name = "Coldtouch Phantom Wraps", qty = 1, level = 55 },
    { id = 22655, name = "Glacial Wrists", qty = 1, level = 60 },
    { id = 22654, name = "Glacial Gloves", qty = 1, level = 60 },
  } },
  { name = "Frost resistance: leather", items = {
    { id = 23020, name = "Polar Helmet", qty = 1, level = 60 },
    { id = 22941, name = "Polar Shoulder Pads", qty = 1, level = 60 },
    { id = 22661, name = "Polar Tunic", qty = 1, level = 60 },
    { id = 13537, name = "Chillhide Bracers", qty = 1, level = 55 },
    { id = 22663, name = "Polar Bracers", qty = 1, level = 60 },
    { id = 22662, name = "Polar Gloves", qty = 1, level = 60 },
  } },
  { name = "Frost resistance: mail", items = {
    { id = 23033, name = "Icy Scale Coif", qty = 1, level = 60 },
    { id = 22967, name = "Icy Scale Spaulders", qty = 1 },
    { id = 22664, name = "Icy Scale Breastplate", qty = 1, level = 60 },
    { id = 22665, name = "Icy Scale Bracers", qty = 1, level = 60 },
    { id = 22666, name = "Icy Scale Gauntlets", qty = 1, level = 60 },
  } },
  { name = "Frost resistance: plate", items = {
    { id = 23019, name = "Icebane Helmet", qty = 1, level = 60 },
    { id = 22940, name = "Icebane Pauldrons", qty = 1, level = 60 },
    { id = 22669, name = "Icebane Breastplate", qty = 1, level = 60 },
    { id = 22671, name = "Icebane Bracers", qty = 1, level = 60 },
    { id = 22670, name = "Icebane Gauntlets", qty = 1, level = 60 },
    { id = 13539, name = "Banshee's Touch", qty = 1, level = 55 },
    { id = 18547, name = "Unmelting Ice Girdle", qty = 1, level = 60 },
  } },
  { name = "Frost resistance: any class", items = {
    { id = 22935, name = "Touch of Frost", qty = 1, level = 60 },
    { id = 18678, name = "Tempestria's Frozen Necklace", qty = 1, level = 56 },
    { id = 22658, name = "Glacial Cloak", qty = 1, level = 60 },
    { id = 12968, name = "Frostweaver Cape", qty = 1, level = 58 },
    { id = 17078, name = "Sapphiron Drape", qty = 1, level = 60 },
    { id = 23028, name = "Hailstone Band", qty = 1, level = 60 },
    { id = 21526, name = "Band of Icy Depths", qty = 1, level = 60 },
    { id = 18813, name = "Ring of Binding", qty = 1, level = 60 },
    { id = 23042, name = "Loatheb's Reflection", qty = 1, level = 60 },
    { id = 22818, name = "The Plague Bearer", qty = 1, level = 60 },
  } },
}

-- the other Qiraji Resonating Crystals count as the group entry (Red, Green, Yellow, Black)
for variant, plain in pairs({ [21321] = 21218, [21323] = 21218, [21324] = 21218, [21176] = 21218 }) do
  ns.SAME_ITEM[variant] = plain
end
