--[[ Wargames Plater - Core/Datos.lua
     Datos del juego (WotLK): control de masas, interrupciones del jugador, iras, ejecuciones por clase,
     texturas propias y medios del juego. Por id de hechizo, comparando por nombre (vale con cualquier rango e idioma). ]]
local _, ns = ...
local WP = ns.WP
local D = {}
WP.Data = D

local function names(ids)
  local t = {}
  for _, id in ipairs(ids) do local n = GetSpellInfo(id); if n then t[n] = true end end
  return t
end

-- Control de masas (van a la fila especial si «cc» está activo)
D.CC_IDS = { 118, 12826, 28271, 28272, 61305, 61721, 61780, 51514, 6215, 17928, 10890, 51724, 38764, 2094, 33786, 53308, 18658,
  14309, 49012, 19503, 20066, 10308, 8643, 1833, 6358, 47860, 10955, 605, 18647, 42917, 44572, 8983, 49802, 7922, 5246,
  12809, 46968, 15487, 1330, 18469, 47476, 42950, 10326, 14327, 6770, 2637, 19386, 60210, 3355, 31661, 20549, 47481, 64044, 853 }
-- Iras (se ven con «iras» y se pueden quitar con tranquilizar)
D.ENRAGE_IDS = { 18499, 12880, 57522, 8599, 52262, 48391, 5229, 63147, 66759, 72143, 72146, 72147, 72148, 70371, 30485, 34670, 49029 }
-- Ofensivos y defensivos destacables de jugadores (JcJ)
D.OFFENSIVE_IDS = { 12472, 12042, 31884, 51690, 13750, 12292, 1719, 49016, 3045, 34692, 50334, 47241, 10060, 2825, 32182, 16166, 48505 }
D.DEFENSIVE_IDS = { 642, 1022, 45438, 31224, 33206, 47585, 48707, 48792, 871, 22812, 61336, 498, 19263, 5277, 26669, 47788, 6940, 50461 }

WP:OnLoad(function()
  D.CC = names(D.CC_IDS); D.ENRAGE = names(D.ENRAGE_IDS); D.OFFENSIVE = names(D.OFFENSIVE_IDS); D.DEFENSIVE = names(D.DEFENSIVE_IDS)
end)

-- Interrupción del jugador por clase: { id, enfriamiento }
D.INTERRUPTS = {
  ROGUE = { 1766, 10 }, WARRIOR = { 6552, 10 }, MAGE = { 2139, 24 }, SHAMAN = { 57994, 6 }, DEATHKNIGHT = { 47528, 10 },
  HUNTER = { 34490, 20 }, PRIEST = { 15487, 45 }, WARLOCK = { 19647, 24 }, DRUID = { 16979, 15 }, PALADIN = nil,
}
-- Ejecución por clase (porcentaje bajo el que se marca)
D.EXECUTE = { WARRIOR = 20, PALADIN = 20, HUNTER = 20, WARLOCK = 25, PRIEST = 35, ROGUE = 35, MAGE = 35, DEATHKNIGHT = 35, SHAMAN = 20, DRUID = 25 }

-- Colores de tipo de disipación
D.DISPEL = {
  Magic = { 0.2, 0.6, 1.0 }, Curse = { 0.6, 0.0, 1.0 }, Disease = { 0.6, 0.4, 0.0 }, Poison = { 0.0, 0.6, 0.0 },
  none = { 0.8, 0.0, 0.0 }, buff = { 0.0, 0.65, 0.1 }, stealable = { 0.0, 0.55, 1.0 }, enrage = { 0.9, 0.2, 0.1 }, cc = { 0.6, 0.2, 0.9 },
}

-- Texturas propias (Media) y del juego
D.TEXTURES = {
  ["Liso"] = "Interface\\Buttons\\WHITE8X8",
  ["Suave"] = WP.MEDIA .. "BarSuave",
  ["Brillo"] = WP.MEDIA .. "BarBrillo",
  ["Rayas"] = WP.MEDIA .. "BarRayas",
  ["Cristal"] = WP.MEDIA .. "BarCristal",
  ["Blizzard"] = "Interface\\TargetingFrame\\UI-StatusBar",
}
-- cualquier otra barra de SharedMedia vale por su nombre
setmetatable(D.TEXTURES, { __index = function(_, n)
  if type(n) == "string" and n:find("\\", 1, true) then return n end      -- ya es una ruta
  local LSM = type(n) == "string" and LibStub and LibStub("LibSharedMedia-3.0", true)
  return LSM and LSM:Fetch("statusbar", n, true) or nil
end })
D.TEXTURE_LIST = { "Suave", "Brillo", "Cristal", "Rayas", "Liso", "Blizzard" }
D.HIGHLIGHTS = { ["Brillo"] = WP.MEDIA .. "SelGlow", ["Barra"] = WP.MEDIA .. "SelBar", ["Rayas"] = WP.MEDIA .. "SelRayas" }
D.FONTS = {
  { "Fonts\\ARIALN.TTF", "Arial estrecha" }, { "Fonts\\FRIZQT__.TTF", "Friz Quadrata" }, { "Fonts\\MORPHEUS.TTF", "Morpheus" }, { "Fonts\\skurri.ttf", "Skurri" },
}
D.OUTLINES = { { "", "Sin borde" }, { "OUTLINE", "Borde" }, { "THICKOUTLINE", "Borde grueso" }, { "MONOCHROME,OUTLINE", "Monocromo" } }
D.SIDES = {
  { "TOP_OUT", "Encima" }, { "BOTTOM_OUT", "Debajo" }, { "LEFT_OUT", "Fuera a la izquierda" }, { "RIGHT_OUT", "Fuera a la derecha" },
  { "INSIDE_LEFT", "Dentro, izquierda" }, { "INSIDE_RIGHT", "Dentro, derecha" }, { "CENTER", "Centro" },
  { "TOPLEFT_OUT", "Encima, izquierda" }, { "TOPRIGHT_OUT", "Encima, derecha" }, { "BOTTOMLEFT_OUT", "Debajo, izquierda" }, { "BOTTOMRIGHT_OUT", "Debajo, derecha" },
}

D.KINDS = { { "enemynpc", "Enemigos (PNJ)" }, { "enemyplayer", "Enemigos (jugadores)" }, { "friendlynpc", "Aliados (PNJ)" }, { "friendlyplayer", "Aliados (jugadores)" } }
D.SOUNDS = {
  { "Sound\\Interface\\RaidWarning.wav", "Aviso de banda" }, { "Sound\\Interface\\AlarmClockWarning3.wav", "Despertador" },
  { "Sound\\Spells\\PVPFlagTaken.wav", "Bandera" }, { "Sound\\Interface\\ReadyCheck.wav", "Pase de lista" },
  { "Sound\\Doodad\\BellTollAlliance.wav", "Campana" }, { "Sound\\Interface\\iQuestComplete.wav", "Misión" },
}
