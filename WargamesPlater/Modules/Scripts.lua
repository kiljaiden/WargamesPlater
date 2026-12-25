--[[ Wargames Plater - Modules/Scripts.lua
     Scripts y mods en Lua, como los de Plater pero con motor propio.
       · Script: se activa por un AURA, un LANZAMIENTO o un PNJ (nombres o ids). Funciones:
           init(scriptTable) · constructor(self, unit, uf, env, scriptTable) · onshow(...) · onupdate(...) · onhide(...)
         self = icono del aura, barra de lanzamiento o la placa (uf) según el tipo.
       · Mod: código en ganchos: Initialization, Nameplate Created, Nameplate Added, Nameplate Removed,
         Nameplate Updated, Cast Start, Cast Stop, Target Changed, Enter Combat, Leave Combat, Player Logon,
         Raid Target, Receive Comm Message.  Firma: function(modTable, uf, unit, env, ...) .
     Cada script/mod tiene «config» (valores que el usuario cambia en las opciones), entorno por placa (env),
     errores avisados una vez y se pueden compartir con el grupo (con permiso del que lo recibe). ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util

local S = { compiled = {}, errors = {} }
WP.Scripts = S

S.HOOKS = { "Initialization", "Nameplate Created", "Nameplate Added", "Nameplate Removed", "Nameplate Updated", "Cast Start", "Cast Stop",
            "Target Changed", "Enter Combat", "Leave Combat", "Player Logon", "Raid Target", "Receive Comm Message" }
S.FUNCS = { "init", "constructor", "onshow", "onupdate", "onhide" }

-------------------------------------------------------------------------------
-- Ayudas para los scripts (WPL)
-------------------------------------------------------------------------------
local WPL = {}
S.API = WPL
function WPL.SetColor(uf, r, g, b) uf.scriptColor = r and { r, g, b } or nil end
function WPL.ResetColor(uf) uf.scriptColor = nil end
function WPL.SetScale(uf, s) uf.scriptScale = s end
function WPL.SetAlpha(uf, a) uf.scriptAlpha = a end
function WPL.NpcID(uf) return uf.npcId end
function WPL.IsTanking(uf) return uf.threat == 3 end
function WPL.InCombat() return InCombatLockdown() end
function WPL.Refresh(uf) WP:UpdatePlate(uf, true) end
--- Brillo alrededor de cualquier marco
function WPL.Glow(frame, on, r, g, b)
  if not frame.wplGlow then
    frame.wplGlow = frame:CreateTexture(nil, "OVERLAY")
    frame.wplGlow:SetTexture(WP.MEDIA .. "Glow"); frame.wplGlow:SetBlendMode("ADD")
    frame.wplGlow:SetPoint("TOPLEFT", -10, 10); frame.wplGlow:SetPoint("BOTTOMRIGHT", 10, -10)
  end
  frame.wplGlow:SetVertexColor(r or 1, g or 0.85, b or 0.3, 0.8)
  if on then frame.wplGlow:Show() else frame.wplGlow:Hide() end
end
--- Destello de un marco (dura segundos)
function WPL.Flash(frame, duration, r, g, b)
  if not frame.wplFlash then
    frame.wplFlash = frame:CreateTexture(nil, "OVERLAY", nil, 4)
    frame.wplFlash:SetAllPoints(); frame.wplFlash:SetTexture("Interface\\Buttons\\WHITE8X8"); frame.wplFlash:SetBlendMode("ADD")
  end
  local f = frame.wplFlash
  f:SetVertexColor(r or 1, g or 1, b or 1)
  local start, dur = GetTime(), duration or 0.5
  f:Show()
  local t
  t = WP:Every(0.03, function()
    local p = (GetTime() - start) / dur
    if p >= 1 then f:SetAlpha(0); t:Cancel() else f:SetAlpha(0.7 * math.abs(math.sin(p * math.pi * 3))) end
  end)
end
--- Texto grande sobre la placa
function WPL.Text(uf, text, r, g, b, size)
  if not uf.wplText then uf.wplText = uf.over:CreateFontString(nil, "OVERLAY"); uf.wplText:SetPoint("BOTTOM", uf.hb, "TOP", 0, 22) end
  uf.wplText:SetFont("Fonts\\ARIALN.TTF", size or 16, "OUTLINE")
  uf.wplText:SetTextColor(r or 1, g or 1, b or 1)
  uf.wplText:SetText(text or "")
end
--- Mandar un mensaje a los mods de los demás (gancho «Receive Comm Message»)
function WPL.SendComm(modName, msg) WP:Send("MC", U.Serialize({ mod = modName, msg = msg })) end
function WPL.Print(...) WP:Print(...) end
function WPL.Format(n) return U.Num(n) end
function WPL.TimeLeft(sec) return U.Time(sec, true) end

-------------------------------------------------------------------------------
-- Compilar
-------------------------------------------------------------------------------
local ENV = setmetatable({ WPL = WPL, WargamesPlater = WP }, { __index = _G })

local function compile(code, label)
  if not code or not code:find("%S") then return nil end
  local fn, err = loadstring("return " .. code, label)
  if not fn then return nil, err end
  setfenv(fn, ENV)
  local ok, res = pcall(fn)
  if not ok then return nil, res end
  if type(res) ~= "function" then return nil, "el código tiene que ser una función: function(...) ... end" end
  return res
end

local function report(label, err)
  if S.errors[label] then return end
  S.errors[label] = true
  WP:Print("|cffff5c57error en «" .. label .. "»:|r " .. tostring(err))
end

function S:Compile()
  if self.ResetPlates then self:ResetPlates() end
  wipe(self.compiled); wipe(self.errors)
  for i, s in ipairs(WP.db.scripts) do
    if s.enabled ~= false then
      local c = { s = s, fn = {}, trig = {} }
      for _, k in ipairs(self.FUNCS) do
        local fn, err = compile(s.code and s.code[k], s.name .. " · " .. k)
        if err then report(s.name .. " · " .. k, err) end
        c.fn[k] = fn
      end
      for _, t in ipairs(s.triggers or {}) do c.trig[t] = true; c.trig[tonumber(t) or t] = true end
      c.config = {}
      for _, o in ipairs(s.options or {}) do c.config[o.key] = (s.values and s.values[o.key]) end
      for _, o in ipairs(s.options or {}) do if c.config[o.key] == nil then c.config[o.key] = o.default end end
      self.compiled[#self.compiled + 1] = c
      if c.fn.init then local ok, err = pcall(c.fn.init, c.config); if not ok then report(s.name .. " · init", err) end end
    end
  end
  self.mods = {}
  for _, m in ipairs(WP.db.mods) do
    if m.enabled ~= false then
      local c = { m = m, hooks = {}, config = {} }
      for _, o in ipairs(m.options or {}) do c.config[o.key] = (m.values and m.values[o.key]); if c.config[o.key] == nil then c.config[o.key] = o.default end end
      for h, code in pairs(m.hooks or {}) do
        local fn, err = compile(code, m.name .. " · " .. h)
        if err then report(m.name .. " · " .. h, err) end
        c.hooks[h] = fn
      end
      self.mods[#self.mods + 1] = c
    end
  end
  self:Hook("Initialization")
end

--- Ejecuta un gancho en todos los mods
function S:Hook(name, uf, ...)
  for _, c in ipairs(self.mods or {}) do
    local fn = c.hooks[name]
    if fn then
      uf = uf or {}
      uf.wplEnv = uf.wplEnv or {}
      local env = uf.wplEnv[c.m.name] or {}
      uf.wplEnv[c.m.name] = env
      local ok, err = pcall(fn, c.config, uf, uf.unit, env, ...)
      if not ok then report(c.m.name .. " · " .. name, err) end
    end
  end
end

-------------------------------------------------------------------------------
-- Ejecutar scripts sobre una placa
-------------------------------------------------------------------------------
local function run(c, which, self, uf)
  local fn = c.fn[which]
  if not fn then return end
  uf.wplEnv = uf.wplEnv or {}
  local key = "s:" .. c.s.name .. ":" .. tostring(self)
  local env = uf.wplEnv[key] or {}
  uf.wplEnv[key] = env
  if which == "constructor" then
    if env.__built then return end
    env.__built = true
  end
  local ok, err = pcall(fn, self, uf.unit, uf, env, c.config)
  if not ok then report(c.s.name .. " · " .. which, err) end
end

local function activate(c, self, uf, active, set)
  local was = set[self]
  if active and not was then
    set[self] = true
    run(c, "constructor", self, uf); run(c, "onshow", self, uf)
  elseif not active and was then
    set[self] = nil
    run(c, "onhide", self, uf)
  end
  if active then run(c, "onupdate", self, uf) end
end

WP:Listen("UPDATE", function(uf)
  local list = S.compiled
  if #list == 0 then return end
  uf.wplActive = uf.wplActive or {}
  for _, c in ipairs(list) do
    local set = uf.wplActive[c] or {}
    uf.wplActive[c] = set
    local kind = c.s.kind
    if kind == "npc" then
      activate(c, uf, uf, c.trig[uf.name or ""] or (uf.npcId and c.trig[uf.npcId]) or false, set)
    elseif kind == "aura" then
      local seen = {}
      for _, row in ipairs({ uf.auraRow1, uf.auraRow2, uf.specialRow }) do
        for _, f in ipairs(row.icons) do
          if f:IsShown() and f.a and (c.trig[f.a.name] or (f.a.id and c.trig[f.a.id])) then seen[f] = true end
        end
      end
      for f in pairs(set) do if not seen[f] then activate(c, f, uf, false, set) end end
      for f in pairs(seen) do activate(c, f, uf, true, set) end
    elseif kind == "cast" then
      local info = uf.castInfo
      activate(c, uf.cast, uf, info and info.name and (c.trig[info.name] or (info.id and c.trig[info.id])) or false, set)
    end
  end
  S:Hook("Nameplate Updated", uf)
end)

WP:Listen("REMOVED", function(uf)
  if uf.wplActive then
    for c, set in pairs(uf.wplActive) do for self in pairs(set) do run(c, "onhide", self, uf) end end
    wipe(uf.wplActive)
  end
  S:Hook("Nameplate Removed", uf)
  uf.scriptColor, uf.scriptScale, uf.scriptAlpha = nil, nil, nil
  if uf.wplText then uf.wplText:SetText("") end
end)
WP:Listen("CREATED", function(uf) S:Hook("Nameplate Created", uf) end)
WP:Listen("ADDED", function(uf) S:Hook("Nameplate Added", uf) end)
WP:Listen("CAST_START", function(uf, info) S:Hook("Cast Start", uf, info.name) end)
WP:Listen("CAST_STOP", function(uf, info, how) S:Hook("Cast Stop", uf, info.name, how) end)
WP:Listen("TARGET_CHANGED", function() S:Hook("Target Changed") end)
WP:On("PLAYER_REGEN_DISABLED", function() S:Hook("Enter Combat") end)
WP:On("PLAYER_REGEN_ENABLED", function() S:Hook("Leave Combat") end)
WP:On("RAID_TARGET_UPDATE", function() S:Hook("Raid Target") end)
WP:OnLogin(function() S:Compile(); S:Hook("Player Logon") end)
WP:Listen("PROFILE", function() if WP.db then S:Compile() end end)
WP.comm.MC = function(data, sender)
  local t = U.Deserialize(data)
  if type(t) == "table" then S:Hook("Receive Comm Message", nil, sender, t.mod, t.msg) end
end

-------------------------------------------------------------------------------
-- Compartir con el grupo
-------------------------------------------------------------------------------
function S:Share(kind, item)
  local txt = U.Export(kind, item)
  if WP:Send("SC", txt) then WP:Print("«" .. item.name .. "» enviado al grupo.") else WP:Print("tienes que estar en grupo.") end
end
WP.comm.SC = function(data, sender)
  if WP.global.banned[sender] then return end
  local kind, item = U.Import(data)
  if not kind or type(item) ~= "table" then return end
  WP.UI.Confirm(("%s te manda el %s «%s». ¿Lo añades? (Los scripts ejecutan código: acepta solo de gente de confianza.)"):format(sender, kind, item.name or "?"), function()
    S:Add(kind, item)
  end)
end

--- Añade (o sustituye por nombre) un script o mod
function S:Add(kind, item)
  local list = kind == "mod" and WP.db.mods or WP.db.scripts
  for i, x in ipairs(list) do if x.name == item.name then list[i] = item; self:Compile(); WP:Print("actualizado: " .. item.name) return end end
  table.insert(list, item)
  self:Compile()
  WP:Print("añadido: " .. item.name)
end

--- Al recompilar: cierra (onhide) lo que estaba activo con el código viejo
function S:ResetPlates()
  for uf in pairs(WP.active) do
    if uf.wplActive then
      for c, set in pairs(uf.wplActive) do for self2 in pairs(set) do run(c, "onhide", self2, uf) end end
      wipe(uf.wplActive)
    end
    uf.wplEnv = nil
    uf.scriptColor, uf.scriptScale, uf.scriptAlpha = nil, nil, nil
  end
end
