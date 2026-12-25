--[[ Wargames Plater - Core/Engine.lua
     Motor de placas, con dos modos:
       · MODERNO (si el cliente tiene AwesomeWotlk): C_NamePlate, eventos NAME_PLATE_UNIT_ADDED/REMOVED y unidades
         «nameplateN»; la vida, las auras y los lanzamientos se leen de la unidad, como en las versiones modernas.
       · CLÁSICO (sin AwesomeWotlk, para todos): se buscan las placas entre los hijos de WorldFrame, se leen sus barras y
         textos, y se empareja cada placa con una unidad cuando se puede (objetivo, foco, ratón); el resto llega por el
         registro de combate (auras y lanzamientos por GUID o nombre).
     Cada placa del juego recibe un «uf» propio (WP.Plate lo dibuja). Para el resto del addon todo es igual:
       uf.unit (unidad o nil), uf.guid, uf.name, uf.level, uf.kind, uf.isPlayer, uf.class, uf.npcId, uf.reaction,
       uf.classification, uf.isTarget, uf.isFocus, uf.isMouse, uf.hp, uf.hpMax, uf.threat, uf.raidIcon, uf.tapped ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util

WP.plates = {}      -- [placa del juego] = uf
WP.active = {}      -- [uf] = true mientras se ve
WP.byToken = {}     -- [nameplateN] = uf (moderno)
WP.guidName = {}    -- [nombre de jugador] = guid (para el modo clásico)

WP.modern = (C_NamePlate and C_NamePlate.GetNamePlateForUnit) and true or false

-------------------------------------------------------------------------------
-- Piezas del juego de una placa (3.3.5a): hijos = vida, lanzamiento; regiones en orden fijo
-------------------------------------------------------------------------------
local BORDER = "Interface\\Tooltips\\Nameplate-Border"
local function HasBorder(f)
  if not f or not f.GetRegions then return false end
  local r = select(2, f:GetRegions())
  return r and r.GetObjectType and r:GetObjectType() == "Texture" and r:GetTexture() == BORDER or false
end

-- Marco que guarda las piezas: la propia placa o, con addons como !_VirtualPlate (que mueve vida, lanzamiento,
-- nombre y nivel a un marco «Visual» hijo de la placa), ese marco hijo.
local function Source(plate)
  if HasBorder(plate) then return plate end
  local kids = { plate:GetChildren() }
  for i = 1, #kids do if HasBorder(kids[i]) then return kids[i] end end
end

local function Blizzard(plate)
  local src = Source(plate)
  if not src then return { missing = true } end
  local hb, cb
  local kids = { src:GetChildren() }
  for i = 1, #kids do
    local k = kids[i]
    if k.GetObjectType and k:GetObjectType() == "StatusBar" then
      if not hb then hb = k elseif not cb then cb = k end
    end
  end
  local threat, border, cbBorder, cbShield, cbIcon, highlight, nameText, levelText, bossIcon, raidIcon, eliteIcon = src:GetRegions()
  return { src = src, hb = hb, cb = cb, threat = threat, border = border, cbBorder = cbBorder, cbShield = cbShield, cbIcon = cbIcon,
           highlight = highlight, name = nameText, level = levelText, boss = bossIcon, raid = raidIcon, elite = eliteIcon }
end

local function IsPlate(f)
  if WP.plates[f] then return false end
  if f:GetName() then return false end
  local r = select(2, f:GetRegions())
  return HasBorder(f)
end

--- Esconde lo del juego sin romperlo (se siguen leyendo sus valores).
-- El nombre y el nivel del juego no basta con ponerlos transparentes: el cliente los vuelve a pintar (era el nombre
-- blanco que salía detrás del nuestro). Se esconden, se sacan fuera de la pantalla y, si algo los vuelve a mostrar,
-- se esconden otra vez. Su texto se sigue pudiendo leer.
local function Bury(fs)
  if not fs then return end
  fs.wpAllow = nil
  fs:SetAlpha(0)
  if not fs.wpBuried then
    fs.wpBuried = true
    fs.wpPoints = {}
    for i = 1, fs:GetNumPoints() do fs.wpPoints[i] = { fs:GetPoint(i) } end
    hooksecurefunc(fs, "Show", function(self) if not self.wpAllow then self:Hide() end end)
    hooksecurefunc(fs, "SetAlpha", function(self, a) if not self.wpAllow and a and a > 0 then self:SetAlpha(0) end end)
  end
  fs:ClearAllPoints(); fs:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -2000, -2000)
  fs:Hide()
end
local function Unbury(fs)
  if not fs or not fs.wpBuried then if fs then fs:SetAlpha(1) end return end
  fs.wpAllow = true
  fs:ClearAllPoints()
  for _, p in ipairs(fs.wpPoints or {}) do fs:SetPoint(unpack(p)) end
  fs:SetAlpha(1); fs:Show()
end
WP.BuryText = Bury
-- Las barras, el icono, el escudo, la calavera... cuelgan de un marco siempre oculto. No basta con hacerlos transparentes:
-- al empezar un lanzamiento (o al cambiar la amenaza, el ratón o la marca) el cliente les devuelve la opacidad y salía
-- la barra de casteo antigua debajo de la nuestra. Aquí no se pueden ver, y su valor se sigue leyendo igual.
local OCULTO = CreateFrame("Frame"); OCULTO:Hide()
local PIEZAS = { "hb", "cb", "cbBorder", "cbShield", "cbIcon", "highlight", "boss", "raid", "elite" }
-- El borde y el brillo de amenaza se quedan en la placa, que es por donde otros addons la reconocen: se pintan con una
-- sola esquina transparente de su dibujo.
local LISAS = { "border", "threat" }
local function HideBlizzard(b)
  for _, k in ipairs(PIEZAS) do
    local r = b[k]
    if r and r.SetParent and r:GetParent() ~= OCULTO then r.wpParent = r:GetParent(); r:SetParent(OCULTO) end
  end
  for _, k in ipairs(LISAS) do
    local r = b[k]
    if r and r.SetTexCoord then
      if not r.wpCoord then r.wpCoord = { r:GetTexCoord() } end
      r:SetTexCoord(0, 0, 0, 0, 0, 0, 0, 0); r:SetAlpha(0)
    end
  end
  Bury(b.name)
  Bury(b.level)
end
WP.HideBlizzard = HideBlizzard
function WP.ShowBlizzard(b)
  for _, k in ipairs(PIEZAS) do
    local r = b[k]
    if r and r.wpParent then r:SetParent(r.wpParent); r.wpParent = nil; r:SetAlpha(1) end
  end
  for _, k in ipairs(LISAS) do
    local r = b[k]
    if r and r.wpCoord then r:SetTexCoord(unpack(r.wpCoord)); r.wpCoord = nil; r:SetAlpha(1) end
  end
  Unbury(b.name); Unbury(b.level)
end
--- ¿Se ha escapado alguna pieza? (otro addon la ha vuelto a colgar de la placa)
local function Suelta(b)
  for _, k in ipairs(PIEZAS) do local r = b[k]; if r and r.GetParent and r:GetParent() ~= OCULTO then return true end end
  return b.border and b.border.GetTexCoord and select(8, b.border:GetTexCoord()) ~= 0 or false
end

-- en el modo clásico, la barra de lanzamiento del juego avisa sola
function WP.HookCast(uf)
  local cb = uf.b.cb
  if not cb or uf.hookedCB == cb then return end
  uf.hookedCB = cb
  -- (oculta no llegan OnShow ni OnHide; sus valores sí)
  local visto = false
  local function mira() local v = cb:IsShown() and true or false; if v ~= visto and uf.b.cb == cb then visto = v; WP:Fire("BLIZZ_CAST", uf, v) end end
  if not WP.modern then uf.miraCB = mira end
end

--- Vuelve a buscar las piezas del juego si faltan (otro addon pudo moverlas) y las esconde
function WP.CheckBlizzard(uf)
  local b = uf.b
  if b.missing or not b.name or not b.hb or (b.src and b.src ~= uf.plate and b.src:GetParent() ~= uf.plate) then
    local nb = Blizzard(uf.plate)
    if not nb.missing then uf.b = nb; WP.HookCast(uf) end
  end
  if not uf.disabled then HideBlizzard(uf.b); if WP.HideForeign then WP.HideForeign(uf) end end
end

-------------------------------------------------------------------------------
-- Alta de una placa
-------------------------------------------------------------------------------
local function Setup(plate)
  if WP.plates[plate] then return WP.plates[plate] end
  local uf = CreateFrame("Frame", nil, plate)
  uf:SetFrameLevel(plate:GetFrameLevel() + 2)
  uf.plate = plate
  uf.b = Blizzard(plate)
  HideBlizzard(uf.b)
  WP.plates[plate] = uf
  WP.Plate:Build(uf)
  plate:HookScript("OnShow", function() if not WP.modern then WP:Added(uf) end end)
  plate:HookScript("OnHide", function() if not WP.modern then WP:Removed(uf) end end)
  WP.HookCast(uf)
  WP:Fire("CREATED", uf)
  if plate:IsShown() and not WP.modern then WP:Added(uf) end
  return uf
end

-------------------------------------------------------------------------------
-- Identidad
-------------------------------------------------------------------------------
local function NpcID(guid)
  if not guid then return end
  local k = tonumber(guid:sub(5, 5), 16)
  if not k or (k % 8 ~= 3 and k % 8 ~= 5) then return end
  return tonumber(guid:sub(9, 12), 16)
end
WP.NpcID = NpcID

-- color de la barra de vida del juego -> reacción (modo clásico)
local function ReactionFromColor(r, g, b)
  if r > 0.9 and g < 0.2 and b < 0.2 then return "hostile", false end
  if r > 0.9 and g > 0.9 and b < 0.2 then return "neutral", false end
  if r < 0.2 and g > 0.9 and b < 0.2 then return "friendly", false end
  if r < 0.2 and g < 0.2 and b > 0.9 then return "friendly", true end
  if math.abs(r - g) < 0.05 and math.abs(g - b) < 0.05 and r > 0.4 and r < 0.6 then return "hostile", false, nil, true end -- gris: no es tuyo
  for class, c in pairs(RAID_CLASS_COLORS) do
    if U.SameColor(r, g, b, c.r, c.g, c.b, 0.03) then return "hostile", true, class end
  end
  return "hostile", false
end

function WP:Identify(uf)
  local b = uf.b
  local unit = uf.unit
  if unit and UnitExists(unit) then
    uf.name = UnitName(unit)
    uf.guid = UnitGUID(unit)
    uf.level = UnitLevel(unit)
    uf.isPlayer = UnitIsPlayer(unit) and true or false
    uf.class = uf.isPlayer and select(2, UnitClass(unit)) or nil
    local r = UnitReaction(unit, "player") or 4
    uf.reaction = (UnitIsFriend("player", unit) and "friendly") or (r == 4 and "neutral") or "hostile"
    local cls = UnitClassification(unit)
    uf.classification = (cls == "worldboss" or uf.level == -1) and "boss" or (cls == "rareelite" and "rareelite") or cls
    uf.tapped = UnitIsTapped(unit) and not UnitIsTappedByPlayer(unit) or false
  else
    uf.name = b.name and b.name:GetText() or uf.name
    local lt = b.level and b.level:GetText()
    uf.level = tonumber(lt) or (b.boss and b.boss:IsShown() and -1) or uf.level
    local r, g, bb = 1, 0, 0
    if b.hb then r, g, bb = b.hb:GetStatusBarColor() end
    local react, isPlayer, class, tapped = ReactionFromColor(r, g, bb)
    uf.reaction, uf.isPlayer, uf.tapped = react, isPlayer, tapped or false
    if class then uf.class = class end
    if not isPlayer then uf.class = nil end
    local elite = b.elite and b.elite:IsShown()
    uf.classification = (b.boss and b.boss:IsShown() and "boss") or (elite and "elite") or "normal"
    if uf.isPlayer and uf.name and not uf.guid then uf.guid = WP.guidName[uf.name] end
  end
  uf.npcId = (not uf.isPlayer) and NpcID(uf.guid) or nil
  if uf.reaction == "friendly" then uf.kind = uf.isPlayer and "friendlyplayer" or "friendlynpc"
  else uf.kind = uf.isPlayer and "enemyplayer" or "enemynpc" end
end

-------------------------------------------------------------------------------
-- Ciclo de vida
-------------------------------------------------------------------------------
function WP:Added(uf)
  if self.active[uf] then self:Removed(uf, true) end
  self.active[uf] = true
  WP.CheckBlizzard(uf)
  uf.guid, uf.class, uf.npcId, uf.isTarget, uf.isFocus, uf.isMouse = nil, nil, nil, false, false, false
  if not self.modern then uf.unit = nil end
  self:Identify(uf)
  uf.addedAt = GetTime()
  self.Plate:Apply(uf)
  self:Fire("ADDED", uf)
  self:UpdatePlate(uf, true)
end

function WP:Removed(uf, quiet)
  if not self.active[uf] then return end
  self.active[uf] = nil
  self:Fire("REMOVED", uf)
  if uf.unit and self.byToken[uf.unit] == uf then self.byToken[uf.unit] = nil end
  if self.modern then uf.unit = nil end
  uf.guid = nil
end

-- MODERNO (AwesomeWotlk)
if WP.modern then
  WP:On("NAME_PLATE_CREATED", function(plate) Setup(plate) end)
  WP:On("NAME_PLATE_UNIT_ADDED", function(token)
    local plate = C_NamePlate.GetNamePlateForUnit(token)
    if not plate then return end
    local uf = Setup(plate)
    uf.unit = token
    WP.byToken[token] = uf
    WP:Added(uf)
  end)
  WP:On("NAME_PLATE_UNIT_REMOVED", function(token)
    local uf = WP.byToken[token]
    if uf then WP:Removed(uf) end
  end)
end

--- Placa de una unidad (target, focus, mouseover...) o de un GUID
function WP:PlateForUnit(unit)
  if self.modern then
    local p = C_NamePlate.GetNamePlateForUnit(unit)
    return p and self.plates[p]
  end
  local guid = UnitGUID(unit)
  for uf in pairs(self.active) do if guid and uf.guid == guid then return uf end end
  if UnitIsUnit(unit, "target") then for uf in pairs(self.active) do if uf.isTarget then return uf end end end
end
function WP:PlateForGUID(guid, name)
  if not guid and not name then return end
  if self.modern and guid and C_NamePlate.GetNamePlateByGUID then
    local p = C_NamePlate.GetNamePlateByGUID(guid)
    if p then return self.plates[p] end
  end
  local byName, n = nil, 0
  for uf in pairs(self.active) do
    if guid and uf.guid == guid then return uf end
    if name and uf.name == name then byName = uf; n = n + 1 end
  end
  if n == 1 then return byName end      -- solo si el nombre no se repite
end

-------------------------------------------------------------------------------
-- Bucle: busca placas nuevas (clásico) y actualiza las visibles
-------------------------------------------------------------------------------
local lastChildren, throttle = 0, 0
local loop = CreateFrame("Frame")
loop:SetScript("OnUpdate", function(_, el)
  if not WP.db then return end
  if not WP.modern then
    local n = WorldFrame:GetNumChildren()
    if n ~= lastChildren then
      lastChildren = n
      local kids = { WorldFrame:GetChildren() }
      for i = 1, #kids do if IsPlate(kids[i]) then Setup(kids[i]) end end
    end
  end
  -- objetivo y ratón: cada fotograma en el modo clásico (el juego cambia la opacidad de las placas)
  local hasTarget = UnitExists("target")
  for uf in pairs(WP.active) do
    if not WP.modern then
      local a = uf.plate:GetAlpha()
      local wasTarget = uf.isTarget
      uf.isTarget = hasTarget and a > 0.99
      uf.isMouse = uf.b.highlight and uf.b.highlight:IsShown() or false
      if uf.isTarget ~= wasTarget then WP:Fire("TARGET_PLATE", uf) end
      if uf.miraCB and not uf.disabled then uf.miraCB() end
    end
    if not uf.disabled then uf.plate:SetAlpha(1) end      -- la opacidad la lleva Wargames Plater (en los dos motores)
  end
  throttle = throttle + el
  local rate = WP.db.performance.throttle or 0.1
  if throttle < rate then
    for uf in pairs(WP.active) do WP.Plate:Animate(uf, el) end
    return
  end
  local dt = throttle
  throttle = 0
  for uf in pairs(WP.active) do WP:UpdatePlate(uf, false, dt) end
end)

--- Actualización de una placa (vida, colores, textos, objetivo, amenaza, auras...)
function WP:UpdatePlate(uf, full, dt)
  if not self.active[uf] then return end
  if uf.disabled and not full then return end
  local bn = uf.b and uf.b.name
  if bn and not uf.disabled and (bn:IsShown() or bn:GetAlpha() > 0) then Bury(bn); Bury(uf.b.level) end
  if not uf.disabled and Suelta(uf.b) then HideBlizzard(uf.b) end
  local unit = uf.unit
  if self.modern then
    uf.isTarget = UnitIsUnit(unit, "target") and true or false
    uf.isMouse = UnitIsUnit(unit, "mouseover") and true or false
    uf.isFocus = UnitIsUnit(unit, "focus") and true or false
    uf.hp, uf.hpMax = UnitHealth(unit), UnitHealthMax(unit)
    uf.raidIcon = GetRaidTargetIndex(unit)
    uf.inCombat = UnitAffectingCombat(unit)
  else
    -- emparejar con una unidad si se puede
    local tok
    if uf.isTarget then tok = "target" elseif uf.isMouse and UnitExists("mouseover") then tok = "mouseover" end
    if tok then
      local g = UnitGUID(tok)
      if g and g ~= uf.guid then uf.guid = g; uf.npcId = (not uf.isPlayer) and NpcID(g) or nil; if uf.isPlayer then WP.guidName[uf.name] = g end end
    end
    if not tok and uf.guid and uf.guid == UnitGUID("focus") then tok = "focus" end
    uf.unit = tok
    uf.isFocus = uf.guid ~= nil and uf.guid == UnitGUID("focus")
    local hb = uf.b.hb
    if not hb then return end
    local _, mx = hb:GetMinMaxValues()
    uf.hp, uf.hpMax = hb:GetValue(), mx
    -- marca de banda: la textura del juego dice cuál es
    local ri = uf.b.raid
    if ri and ri:IsShown() then
      local l, _, t = ri:GetTexCoord()
      uf.raidIcon = math.floor(l * 4 + 0.5) + math.floor(t * 4 + 0.5) * 4 + 1
    else uf.raidIcon = nil end
    if full or (dt and dt > 0) then
      local before = uf.kind
      WP:Identify(uf)
      if before ~= uf.kind then self.Plate:Apply(uf) end
    end
    uf.inCombat = tok and UnitAffectingCombat(tok) or nil
  end
  self.Threat:Update(uf)
  self.Plate:Update(uf, full)
  self:Fire("UPDATE", uf, dt)
end

--- Vuelve a dibujar todas las placas (al cambiar opciones)
function WP:RefreshAll()
  for uf in pairs(self.active) do self.Plate:Apply(uf); self:UpdatePlate(uf, true) end
end
WP:Listen("PROFILE", function() if WP.Plate then WP:RefreshAll() end end)

-- nombres de jugadores -> GUID (para el modo clásico)
local function learn(unit) local n, g = UnitName(unit), UnitGUID(unit); if n and g and UnitIsPlayer(unit) then WP.guidName[n] = g end end
WP:On("PLAYER_TARGET_CHANGED", function()
  learn("target")
  WP:Fire("TARGET_CHANGED")
  for uf in pairs(WP.active) do WP:UpdatePlate(uf) end
end)
WP:On("UPDATE_MOUSEOVER_UNIT", function() learn("mouseover") end)
WP:On("PLAYER_FOCUS_CHANGED", function() learn("focus"); for uf in pairs(WP.active) do WP:UpdatePlate(uf) end end)
WP:On("RAID_TARGET_UPDATE", function() for uf in pairs(WP.active) do WP:UpdatePlate(uf) end end)

-- moderno: si cambia la reacción de una unidad (se vuelve hostil...), se vuelve a identificar
WP:On("UNIT_FACTION", function(unit)
  local uf = WP.modern and WP.byToken[unit]
  if uf and WP.active[uf] then WP:Identify(uf); WP.Plate:Apply(uf); WP:UpdatePlate(uf, true) end
end)
-- clásico: el color de clase en las placas enemigas permite saber que es un jugador y de qué clase
WP:OnLogin(function()
  if not WP.modern and GetCVar("ShowClassColorInNameplate") ~= "1" then SetCVar("ShowClassColorInNameplate", 1) end
end)
