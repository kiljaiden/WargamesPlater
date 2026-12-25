--[[ Wargames Plater - Core/Core.lua
     Núcleo propio: eventos, temporizadores, perfiles (por personaje), mensajes entre addons y órdenes.
     Wargames Plater toma las ideas de Plater (Tercioo) y las rehace desde cero para 3.3.5a, con código y arte propios.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local WP = {}
ns.WP = WP
ns.P = WP          -- el kit de interfaz usa ns.P
_G.WargamesPlater = WP

WP.name = ADDON
WP.version = GetAddOnMetadata(ADDON, "Version") or "1.0.0"
WP.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
WP.PREFIX = "WPLT"
WP.player = UnitName("player")
WP.realm = GetRealmName()

function WP:Print(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage("|cffe8464aWargames Plater|r: " .. table.concat(t, " "))
end

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then geterrorhandler()(err) end
  return ok, err
end
WP.Safe = safe

-------------------------------------------------------------------------------
-- Eventos y mensajes internos
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local handlers = {}
function WP:On(event, fn)
  if not handlers[event] then handlers[event] = {}; ev:RegisterEvent(event) end
  table.insert(handlers[event], fn)
end
ev:SetScript("OnEvent", function(_, event, ...) for _, fn in ipairs(handlers[event]) do safe(fn, ...) end end)

local bus = {}
function WP:Listen(msg, fn) bus[msg] = bus[msg] or {}; table.insert(bus[msg], fn) end
function WP:Fire(msg, ...) if bus[msg] then for _, fn in ipairs(bus[msg]) do safe(fn, ...) end end end

-------------------------------------------------------------------------------
-- Temporizadores
-------------------------------------------------------------------------------
local timers = {}
local tf = CreateFrame("Frame")
tf:Hide()
tf:SetScript("OnUpdate", function(self)
  local now = GetTime()
  for i = #timers, 1, -1 do
    local x = timers[i]
    if x.dead then table.remove(timers, i)
    elseif now >= x.t then
      if x.every then x.t = now + x.every else table.remove(timers, i) end
      safe(x.fn)
    end
  end
  if #timers == 0 then self:Hide() end
end)
function WP:After(sec, fn)
  local x = { t = GetTime() + (sec or 0), fn = fn }
  function x:Cancel() self.dead = true end
  timers[#timers + 1] = x
  tf:Show()
  return x
end
function WP:Every(sec, fn) local x = self:After(sec, fn); x.every = sec; return x end

-------------------------------------------------------------------------------
-- Perfiles: WargamesPlaterDB = { profiles = {}, chars = { ["Nombre-Reino"] = perfil }, global = {...} }
-------------------------------------------------------------------------------
local function copy(t)
  if type(t) ~= "table" then return t end
  local r = {}
  for k, v in pairs(t) do r[k] = copy(v) end
  return r
end
WP.Copy = copy
local function merge(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then dst[k] = copy(v)
    elseif type(v) == "table" and type(dst[k]) == "table" and not v.__list then merge(dst[k], v) end
  end
end
WP.Merge = merge

WP.GLOBAL_DEFAULTS = {
  npcCache = {},       -- [npcId] = { name, zone }
  spellCache = {},     -- [spellId] = { name, npc, zone } lanzamientos vistos
  durations = {},      -- [spellId] = duración aprendida
  win = { w = 1120, h = 720 },
  minimap = { hide = false, angle = 230 },
  banned = {},         -- jugadores de los que no se aceptan scripts
  firstRun = true,
}

function WP:CharKey() return self.player .. " - " .. self.realm end

function WP:LoadProfile(name)
  local db = WargamesPlaterDB
  if not db.profiles[name] then db.profiles[name] = copy(self.DEFAULTS) end
  merge(db.profiles[name], self.DEFAULTS)
  db.chars[self:CharKey()] = name
  self.profileName = name
  self.db = db.profiles[name]
  self:Fire("PROFILE")
end

WP.onLoad, WP.onLogin = {}, {}
function WP:OnLoad(fn) table.insert(self.onLoad, fn) end
function WP:OnLogin(fn) table.insert(self.onLogin, fn) end
WP:On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  WargamesPlaterDB = WargamesPlaterDB or {}
  local db = WargamesPlaterDB
  db.profiles = db.profiles or {}
  db.chars = db.chars or {}
  db.global = db.global or {}
  merge(db.global, WP.GLOBAL_DEFAULTS)
  WP.global = db.global
  WP:LoadProfile(db.chars[WP:CharKey()] or "Wargames")
  for _, fn in ipairs(WP.onLoad) do safe(fn) end
end)
WP:On("PLAYER_LOGIN", function()
  WP.player = UnitName("player")
  WP.class = select(2, UnitClass("player"))
  for _, fn in ipairs(WP.onLogin) do safe(fn) end
  WP:Print(("listo (%s). |cffe8464a/wplater|r abre las opciones."):format(WP.modern and "motor moderno con AwesomeWotlk" or "motor clásico"))
end)

-------------------------------------------------------------------------------
-- Mensajes entre addons (compartir scripts y perfiles): "tipo\tid\tparte\ttotal\tdatos"
-------------------------------------------------------------------------------
WP.comm = {}
local queue, sending = {}, false
local function pump()
  local m = table.remove(queue, 1)
  if not m then sending = false return end
  SendAddonMessage(WP.PREFIX, m[1], m[2], m[3])
  WP:After(0.08, pump)
end
local msgId = 0
function WP:Send(kind, payload, chan, target)
  chan = chan or (GetNumRaidMembers() > 0 and "RAID" or (GetNumPartyMembers() > 0 and "PARTY"))
  if not chan then return false end
  msgId = (msgId % 999) + 1
  payload = payload or ""
  local size = 220
  local total = math.max(1, math.ceil(#payload / size))
  for i = 1, total do queue[#queue + 1] = { kind .. "\t" .. msgId .. "\t" .. i .. "\t" .. total .. "\t" .. payload:sub((i - 1) * size + 1, i * size), chan, target } end
  if not sending then sending = true; pump() end
  return true
end
local partial = {}
WP:On("CHAT_MSG_ADDON", function(prefix, msg, chan, sender)
  if prefix ~= WP.PREFIX or sender == WP.player then return end
  local kind, id, i, total, data = msg:match("^([^\t]+)\t(%d+)\t(%d+)\t(%d+)\t(.*)$")
  if not kind then return end
  i, total = tonumber(i), tonumber(total)
  local key = sender .. ":" .. id
  local p = partial[key] or { n = 0 }
  partial[key] = p
  if not p[i] then p[i] = data; p.n = p.n + 1 end
  if p.n < total then return end
  partial[key] = nil
  local fn = WP.comm[kind]
  if fn then safe(fn, table.concat(p, "", 1, total), sender, chan) end
end)

-------------------------------------------------------------------------------
-- Órdenes
-------------------------------------------------------------------------------
WP.slash, WP.slashHelp = {}, {}
function WP:Slash(words, desc, fn)
  for _, w in ipairs(words) do self.slash[w] = fn end
  table.insert(self.slashHelp, { words[1], desc })
end
SLASH_WARGAMESPLATER1 = "/wplater"
SLASH_WARGAMESPLATER2 = "/wargamesplater"
SLASH_WARGAMESPLATER3 = "/placas"
SlashCmdList.WARGAMESPLATER = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower()
  if not cmd then if WP.Options then WP.Options:Toggle() end return end
  if cmd == "ayuda" or cmd == "help" then
    WP:Print("órdenes:")
    for _, h in ipairs(WP.slashHelp) do DEFAULT_CHAT_FRAME:AddMessage("  |cffe8464a/wplater " .. h[1] .. "|r  " .. h[2]) end
    return
  end
  local fn = WP.slash[cmd]
  if fn then fn(rest) else WP:Print("orden desconocida. Escribe /wplater ayuda.") end
end
BINDING_HEADER_WARGAMESPLATER = "Wargames Plater"
BINDING_NAME_WARGAMESPLATER_TOGGLE = "Abrir o cerrar las opciones"
BINDING_NAME_WARGAMESPLATER_ENEMIES = "Mostrar u ocultar placas enemigas"
BINDING_NAME_WARGAMESPLATER_FRIENDS = "Mostrar u ocultar placas aliadas"
