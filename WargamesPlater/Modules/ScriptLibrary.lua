--[[ Wargames Plater - Modules/ScriptLibrary.lua
     Biblioteca propia de scripts y mods (se añade sola a cada perfil la primera vez y cuando hay versión nueva;
     los que el usuario ya tiene con el mismo nombre no se tocan). Todo el código es propio. ]]
local _, ns = ...
local WP = ns.WP

local LIB_VERSION = 1

local SCRIPTS = {
  {
    name = "Lanzamiento importante", kind = "cast", enabled = true, author = "Wargames",
    desc = "Brillo y destello en la barra de lanzamiento de los hechizos de la lista (añade los que quieras vigilar).",
    triggers = {},
    options = { { key = "pulso", label = "Pulso de la barra", type = "toggle", default = true } },
    code = {
      onshow = [=[function(self, unit, uf, env, cfg)
  WPL.Glow(self, true, 1, 0.3, 0.85)
  WPL.Flash(self, 0.6, 1, 0.6, 1)
end]=],
      onupdate = [=[function(self, unit, uf, env, cfg)
  if cfg.pulso and self.wplGlow then self.wplGlow:SetAlpha(0.5 + 0.5 * math.abs(math.sin(GetTime() * 7))) end
end]=],
      onhide = [=[function(self, unit, uf, env, cfg)
  WPL.Glow(self, false)
end]=],
    },
  },
  {
    name = "Cuenta atrás grande", kind = "cast", enabled = true, author = "Wargames",
    desc = "Muestra en grande los segundos que faltan de los lanzamientos de la lista.",
    triggers = {},
    code = {
      onupdate = [=[function(self, unit, uf, env, cfg)
  local i = uf.castInfo
  if i then WPL.Text(uf, ("%.1f"):format(math.max(0, i.finish - GetTime())), 1, 0.85, 0.3, 18) end
end]=],
      onhide = [=[function(self, unit, uf, env, cfg) WPL.Text(uf, "") end]=],
    },
  },
  {
    name = "Alerta de aura", kind = "aura", enabled = true, author = "Wargames",
    desc = "El icono de las auras de la lista crece y brilla.",
    triggers = {},
    options = { { key = "tamano", label = "Tamaño", type = "number", default = 1.3, min = 1, max = 2, step = 0.05 } },
    code = {
      onshow = [=[function(self, unit, uf, env, cfg) self:SetScale(cfg.tamano or 1.3); WPL.Glow(self, true, 1, 0.8, 0.2) end]=],
      onhide = [=[function(self, unit, uf, env, cfg) self:SetScale(1); WPL.Glow(self, false) end]=],
    },
  },
  {
    name = "Destello al caducar", kind = "aura", enabled = true, author = "Wargames",
    desc = "El icono parpadea cuando a un aura de la lista le quedan menos de los segundos elegidos.",
    triggers = {},
    options = { { key = "segundos", label = "Segundos", type = "number", default = 3, min = 1, max = 10, step = 1 } },
    code = {
      onupdate = [=[function(self, unit, uf, env, cfg)
  local a = self.a
  local left = a and a.expires and a.expires > 0 and (a.expires - GetTime()) or 99
  if left < (cfg.segundos or 3) then self:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 8))) else self:SetAlpha(1) end
end]=],
      onhide = [=[function(self, unit, uf, env, cfg) self:SetAlpha(1) end]=],
    },
  },
  {
    name = "Unidad importante", kind = "npc", enabled = true, author = "Wargames",
    desc = "Placas más grandes y de otro color para los PNJ de la lista (Val'kyr, espíritus, bombas, mocos...).",
    triggers = { 36609, 37799, 36701, 38454, 37697, 37562, 34607 },
    options = { { key = "escala", label = "Escala", type = "number", default = 1.25, min = 1, max = 2, step = 0.05 },
                { key = "color", label = "Color", type = "color", default = { 0.95, 0.3, 0.95 } } },
    code = {
      onshow = [=[function(self, unit, uf, env, cfg)
  WPL.SetScale(uf, cfg.escala or 1.25)
  local c = cfg.color or { 0.95, 0.3, 0.95 }
  WPL.SetColor(uf, c[1], c[2], c[3])
  WPL.Glow(uf.hb, true, c[1], c[2], c[3])
end]=],
      onhide = [=[function(self, unit, uf, env, cfg) WPL.SetScale(uf, nil); WPL.ResetColor(uf); WPL.Glow(uf.hb, false) end]=],
    },
  },
}

local MODS = {
  {
    name = "Energía de los PNJ", enabled = false, author = "Wargames",
    desc = "Escribe el maná o la energía de los PNJ encima de su placa (necesita unidad: con AwesomeWotlk siempre).",
    hooks = {
      ["Nameplate Updated"] = [=[function(mod, uf, unit, env)
  if uf.isPlayer or not unit or not UnitExists(unit) then return end
  local mx = UnitPowerMax(unit)
  if mx and mx > 0 then WPL.Text(uf, ("%d%%"):format(UnitPower(unit) / mx * 100), 0.4, 0.7, 1, 11) end
end]=],
    },
  },
  {
    name = "Te está mirando", enabled = true, author = "Wargames",
    desc = "Si un enemigo te tiene de objetivo y no eres tanque, su placa brilla en rojo.",
    hooks = {
      ["Nameplate Updated"] = [=[function(mod, uf, unit, env)
  local on = unit and uf.reaction ~= "friendly" and UnitExists(unit .. "target") and UnitIsUnit(unit .. "target", "player")
    and WargamesPlater.Threat:Role() ~= "tank" and InCombatLockdown()
  WPL.Glow(uf.hb, on and true or false, 1, 0.15, 0.1)
end]=],
    },
  },
  {
    name = "Atenuar fuera de combate", enabled = false, author = "Wargames",
    desc = "En combate, los enemigos que no están luchando se ven más transparentes.",
    options = { { key = "opacidad", label = "Opacidad", type = "number", default = 0.4, min = 0.1, max = 1, step = 0.05 } },
    hooks = {
      ["Nameplate Updated"] = [=[function(mod, uf, unit, env)
  if unit and InCombatLockdown() and uf.reaction ~= "friendly" and not UnitAffectingCombat(unit) and not uf.isTarget then
    WPL.SetAlpha(uf, mod.opacidad or 0.4)
  else WPL.SetAlpha(uf, nil) end
end]=],
    },
  },
  {
    name = "Tótems enemigos pequeños", enabled = false, author = "Wargames",
    desc = "Los tótems de los chamanes enemigos se ven pequeños.",
    hooks = {
      ["Nameplate Added"] = [=[function(mod, uf, unit, env)
  local n = uf.name or ""
  if uf.reaction ~= "friendly" and (n:find("Tótem") or n:find("Totem")) then WPL.SetScale(uf, 0.6) end
end]=],
      ["Nameplate Removed"] = [=[function(mod, uf, unit, env) WPL.SetScale(uf, nil) end]=],
    },
  },
}

local function install(list, target)
  for _, item in ipairs(list) do
    local found = false
    for _, x in ipairs(target) do if x.name == item.name then found = true end end
    if not found then table.insert(target, WP.Copy(item)) end
  end
end

local function check()
  if WP.db and (WP.db.libraryVersion or 0) < LIB_VERSION then
    install(SCRIPTS, WP.db.scripts)
    install(MODS, WP.db.mods)
    WP.db.libraryVersion = LIB_VERSION
  end
end
WP:OnLoad(check)
WP:Listen("PROFILE", check)
WP.Library = { scripts = SCRIPTS, mods = MODS }
