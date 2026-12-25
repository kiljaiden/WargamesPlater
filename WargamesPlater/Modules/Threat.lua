--[[ Wargames Plater - Modules/Threat.lua
     Amenaza (rol tanque o daño, automático por actitud/forma/aura) y colores por PNJ (color, nombre nuevo, escala,
     «solo nombre»), con la lista de PNJ vistos para elegirlos en las opciones. ]]
local _, ns = ...
local WP = ns.WP

-------------------------------------------------------------------------------
-- Amenaza
-------------------------------------------------------------------------------
local T = {}
WP.Threat = T

function T:Role()
  local r = WP.db.threat.role
  if r ~= "auto" then return r end
  local class = WP.class
  local form = GetShapeshiftForm and GetShapeshiftForm() or 0
  if class == "WARRIOR" and form == 2 then return "tank" end
  if class == "DRUID" and form == 1 then return "tank" end
  if class == "DEATHKNIGHT" and form == 2 then return "tank" end
  if class == "PALADIN" then
    local rf = GetSpellInfo(25780)
    if rf and UnitBuff("player", rf) then return "tank" end
  end
  return "dps"
end

local function OtherTankHasIt(unit)
  if not unit then return false end
  local tt = unit .. "target"
  if not UnitExists(tt) or UnitIsUnit(tt, "player") then return false end
  if GetPartyAssignment and GetPartyAssignment("MAINTANK", tt) then return true end
  if UnitGroupRolesAssigned then local isTank = UnitGroupRolesAssigned(tt); if isTank then return true end end
  return false
end

function T:Update(uf)
  local db = WP.db.threat
  uf.threatColor, uf.threatGlowColor, uf.threatFlash, uf.threatBad = nil, nil, nil, nil
  if not db.enabled or uf.reaction == "friendly" or uf.isPlayer then return end
  if uf.reaction == "neutral" and not db.onNeutral then return end
  if db.onlyInCombat and not InCombatLockdown() then return end
  if not db.solo and GetNumPartyMembers() == 0 and GetNumRaidMembers() == 0 then return end
  local status
  if uf.unit and UnitExists(uf.unit) then
    local _, st = UnitDetailedThreatSituation("player", uf.unit)
    status = st
  else
    local g = uf.b.threat
    if g and g:IsShown() then
      local r, gg = g:GetVertexColor()
      status = (gg < 0.2 and 3) or (gg < 0.7 and 2) or 1
    end
  end
  if status == nil then
    if uf.unit and UnitAffectingCombat(uf.unit) then status = 0 else return end
  end
  uf.threat = status
  local role = self:Role()
  local col
  if role == "tank" then
    if status == 3 then col = db.tank.aggro
    elseif status == 2 or status == 1 then col = db.tank.pulling; uf.threatBad = true
    else
      if OtherTankHasIt(uf.unit) then col = db.tank.offtank else col = db.tank.noaggro; uf.threatBad = true end
    end
    if status ~= 3 then uf.threatGlowColor = col; uf.threatFlash = db.flash and uf.threatBad end
  else
    if status >= 2 then col = db.dps.aggro; uf.threatBad = true
    elseif status == 1 then col = db.dps.pulling; uf.threatBad = true
    else col = db.dps.noaggro end
    if status >= 1 then uf.threatGlowColor = col; uf.threatFlash = db.flash end
  end
  if db.colorBar then uf.threatColor = col end
end

-------------------------------------------------------------------------------
-- Colores por PNJ
-------------------------------------------------------------------------------
local Co = {}
WP.Colors = Co

function Co:Npc(uf)
  local list = WP.db.npcColors
  local r = (uf.npcId and list[uf.npcId]) or (uf.name and list[uf.name])
  if r and r.enabled ~= false then return r end
end

-- PNJ vistos (para la lista de las opciones)
WP:Listen("ADDED", function(uf)
  if uf.isPlayer or not uf.name then return end
  local key = uf.npcId or uf.name
  local c = WP.global.npcCache
  if not c[key] then c[key] = { name = uf.name, zone = GetRealZoneText() or "" } end
end)
WP:On("UPDATE_SHAPESHIFT_FORM", function() for uf in pairs(WP.active) do WP:UpdatePlate(uf) end end)
