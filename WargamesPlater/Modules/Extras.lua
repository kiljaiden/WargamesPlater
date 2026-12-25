--[[ Wargames Plater - Modules/Extras.lua
     · Recursos en la placa del objetivo: puntos de combo (pícaro, druida) y runas (caballero de la muerte).
     · Boss mods: los temporizadores de DBM aparecen como iconos con cuenta atrás sobre la placa del jefe.
     · Alcance: placas de enemigos fuera de tu alcance más transparentes (hechizo de alcance por clase).
     · Misiones: marca a los PNJ que te piden en una misión (leyendo su texto de ayuda).
     · Animaciones: la placa se sacude, crece o destella cuando la golpeas con los hechizos que elijas.
     · Barra personal: vida y poder del jugador bajo el personaje.
     · Variables del juego: placas enemigas/aliadas solas en combate y fuera de él; ajustes de AwesomeWotlk. ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util
local M = WP.MEDIA

local function Shown(f, on) if on then f:Show() else f:Hide() end end

-------------------------------------------------------------------------------
-- Recursos (en la placa del objetivo)
-------------------------------------------------------------------------------
local res = CreateFrame("Frame", "WargamesPL_Recursos", UIParent)
res:SetSize(1, 1); res:Hide()
res.dots = {}
for i = 1, 6 do
  local d = res:CreateTexture(nil, "OVERLAY")
  d:SetTexture(M .. "Circle"); d:SetSize(9, 9)
  d.bg = res:CreateTexture(nil, "ARTWORK"); d.bg:SetTexture(M .. "Circle"); d.bg:SetSize(11, 11); d.bg:SetPoint("CENTER", d); d.bg:SetVertexColor(0, 0, 0, 0.8)
  res.dots[i] = d
end
local RUNE_COLORS = { { 1, 0.25, 0.25 }, { 0.35, 0.9, 0.35 }, { 0.35, 0.75, 1 }, { 0.75, 0.35, 1 } }

local function UpdateResources()
  local db = WP.db and WP.db.resources
  if not db or not db.enabled then res:Hide() return end
  local uf = WP:PlateForUnit("target")
  if not uf or not WP.active[uf] or uf.reaction == "friendly" and WP.class ~= "DEATHKNIGHT" then res:Hide() return end
  local n, max, colors = 0, 0, nil
  if WP.class == "ROGUE" or WP.class == "DRUID" then
    n, max = GetComboPoints("player", "target"), 5
    if WP.class == "DRUID" and n == 0 then res:Hide() return end
  elseif WP.class == "DEATHKNIGHT" and db.runes then
    max = 6; colors = {}
    for i = 1, 6 do
      local _, _, ready = GetRuneCooldown(i)
      local t = GetRuneType(i) or 1
      if ready then n = n + 1 end
      colors[i] = { RUNE_COLORS[t], ready }
    end
  else res:Hide() return end
  res:SetParent(uf); res:ClearAllPoints(); res:SetPoint("BOTTOM", uf.hb, "TOP", 0, db.offsetY + 12)
  res:SetScale(db.scale or 1); res:SetFrameLevel(uf:GetFrameLevel() + 10)
  local w = 12
  for i, d in ipairs(res.dots) do
    if i <= max then
      d:ClearAllPoints(); d:SetPoint("CENTER", res, "CENTER", (i - (max + 1) / 2) * w, 0)
      local on, c
      if colors then c = colors[i][1]; on = colors[i][2] else c = db.color; on = i <= n end
      d:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.18)
      d:Show(); d.bg:Show()
    else d:Hide(); d.bg:Hide() end
  end
  res:Show()
end
WP:On("UNIT_COMBO_POINTS", UpdateResources)
WP:On("RUNE_POWER_UPDATE", UpdateResources)
WP:On("RUNE_TYPE_UPDATE", UpdateResources)
WP:Listen("TARGET_CHANGED", function() WP:After(0.05, UpdateResources) end)
WP:Listen("TARGET_PLATE", function() WP:After(0, UpdateResources) end)
WP:Listen("REMOVED", function(uf) if res:GetParent() == uf then res:Hide(); res:SetParent(UIParent) end end)

-------------------------------------------------------------------------------
-- Boss mods: temporizadores de DBM sobre la placa del jefe
-------------------------------------------------------------------------------
local bm = { timers = {} }
local function BossPlate()
  for _, u in ipairs({ "boss1", "boss2", "boss3", "boss4" }) do
    if UnitExists(u) then local uf = WP:PlateForUnit(u); if uf and WP.active[uf] then return uf end end
  end
  if WP.Bosses and WP.Bosses.name then return WP:PlateForGUID(nil, WP.Bosses.name) end
end
local function BMFrame(uf)
  if uf.bossmods then return uf.bossmods end
  local f = CreateFrame("Frame", nil, uf); f:SetSize(1, 1); f.icons = {}
  uf.bossmods = f
  return f
end
local function UpdateBossMods()
  local db = WP.db and WP.db.bossmods
  for uf in pairs(WP.active) do if uf.bossmods then uf.bossmods:Hide() end end
  if not db or not db.enabled or not next(bm.timers) then return end
  local uf = BossPlate()
  if not uf then return end
  local f = BMFrame(uf)
  f:ClearAllPoints(); f:SetPoint("BOTTOM", uf.hb, "TOP", 0, db.offsetY + 20); f:SetFrameLevel(uf:GetFrameLevel() + 12)
  local list = {}
  local now = GetTime()
  for id, t in pairs(bm.timers) do if t.finish > now then list[#list + 1] = t else bm.timers[id] = nil end end
  table.sort(list, function(a, b) return a.finish < b.finish end)
  local s = db.size
  for i = 1, math.min(#list, db.maxIcons or 3) do
    local t = list[i]
    local ic = f.icons[i]
    if not ic then
      ic = CreateFrame("Frame", nil, f); ic:SetSize(s, s)
      ic.edge = ic:CreateTexture(nil, "BACKGROUND"); ic.edge:SetPoint("TOPLEFT", -1, 1); ic.edge:SetPoint("BOTTOMRIGHT", 1, -1); ic.edge:SetTexture("Interface\\Buttons\\WHITE8X8"); ic.edge:SetVertexColor(0, 0, 0)
      ic.tex = ic:CreateTexture(nil, "ARTWORK"); ic.tex:SetAllPoints(); ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      ic.cd = CreateFrame("Cooldown", nil, ic, "CooldownFrameTemplate"); ic.cd:SetAllPoints(); ic.cd:SetReverse(true); ic.cd.noCooldownCount = true
      local o = CreateFrame("Frame", nil, ic); o:SetAllPoints(); o:SetFrameLevel(ic.cd:GetFrameLevel() + 2)
      ic.time = o:CreateFontString(nil, "OVERLAY"); ic.time:SetFont("Fonts\\ARIALN.TTF", 13, "OUTLINE"); ic.time:SetPoint("CENTER")
      ic.text = o:CreateFontString(nil, "OVERLAY"); ic.text:SetFont("Fonts\\ARIALN.TTF", 9, "OUTLINE"); ic.text:SetPoint("BOTTOM", ic, "TOP", 0, 1); ic.text:SetWidth(70)
      ic.glow = ic:CreateTexture(nil, "OVERLAY"); ic.glow:SetTexture(M .. "Glow"); ic.glow:SetBlendMode("ADD"); ic.glow:SetPoint("TOPLEFT", -10, 10); ic.glow:SetPoint("BOTTOMRIGHT", 10, -10)
      f.icons[i] = ic
    end
    ic:SetSize(s, s)
    ic:ClearAllPoints(); ic:SetPoint("BOTTOM", f, "BOTTOM", (i - (math.min(#list, db.maxIcons) + 1) / 2) * (s + 4), 0)
    ic.tex:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_PocketWatch_01")
    ic.cd:SetCooldown(t.finish - t.dur, t.dur)
    local left = t.finish - now
    ic.time:SetText(U.Time(left, true))
    ic.text:SetText(db.text and t.msg or "")
    Shown(ic.glow, db.glow and left < 5)
    if ic.glow:IsShown() then ic.glow:SetVertexColor(1, 0.3, 0.2, 0.4 + 0.4 * math.abs(math.sin(now * 6))) end
    ic:Show()
  end
  for i = math.min(#list, db.maxIcons) + 1, #f.icons do f.icons[i]:Hide() end
  f:Show()
end
WP:OnLogin(function()
  if not (DBM and DBM.RegisterCallback) then return end
  DBM:RegisterCallback("DBM_TimerStart", function(_, id, msg, timer, icon)
    if type(id) ~= "string" or id:lower():find("pull") then return end
    timer = tonumber(timer) or 0
    if timer <= 0 then return end
    bm.timers[id] = { msg = type(msg) == "string" and msg or "", dur = timer, finish = GetTime() + timer, icon = icon }
  end)
  DBM:RegisterCallback("DBM_TimerStop", function(_, id) if id then bm.timers[id] = nil end end)
  DBM:RegisterCallback("DBM_Pull", function(_, mod) WP.Bosses = WP.Bosses or {}; WP.Bosses.name = mod and mod.localization and mod.localization.general and mod.localization.general.name end)
  DBM:RegisterCallback("DBM_Kill", function() wipe(bm.timers) end)
  DBM:RegisterCallback("DBM_Wipe", function() wipe(bm.timers) end)
end)
WP:Every(0.1, function() if WP.db then UpdateBossMods() end end)

-------------------------------------------------------------------------------
-- Alcance (fuera de alcance = más transparente)
-------------------------------------------------------------------------------
local RANGE = { MAGE = 116, WARLOCK = 686, PRIEST = 585, HUNTER = 75, DRUID = 5176, SHAMAN = 403, PALADIN = 62124, WARRIOR = 100, ROGUE = 2764, DEATHKNIGHT = 49576 }
WP:Listen("UPDATE", function(uf)
  if not WP.db.target.rangeEnabled or not uf.unit or uf.reaction == "friendly" then uf.outOfRange = nil return end
  local id = RANGE[WP.class]
  local name = id and GetSpellInfo(id)
  if name and GetSpellInfo(name) then
    local r = IsSpellInRange(name, uf.unit)
    uf.outOfRange = r == 0
  else
    uf.outOfRange = not CheckInteractDistance(uf.unit, 4)
  end
end)

-------------------------------------------------------------------------------
-- Misiones: el texto de ayuda de la unidad dice si es objetivo de una misión («Matar: 3/8»)
-------------------------------------------------------------------------------
local scan = CreateFrame("GameTooltip", "WargamesPLScan", UIParent, "GameTooltipTemplate")
local questCache = {}
local function IsQuest(unit, key)
  if questCache[key] ~= nil and GetTime() - (questCache[key .. "t"] or 0) < 10 then return questCache[key] end
  scan:SetOwner(UIParent, "ANCHOR_NONE"); scan:ClearLines(); scan:SetUnit(unit)
  local q = false
  for i = 2, scan:NumLines() do
    local l = _G["WargamesPLScanTextLeft" .. i]
    local t = l and l:GetText()
    if t and t:find("%d+/%d+") then local a, b = t:match("(%d+)/(%d+)"); if a and tonumber(a) < tonumber(b) then q = true end end
  end
  scan:Hide()
  questCache[key], questCache[key .. "t"] = q, GetTime()
  return q
end
WP:Listen("UPDATE", function(uf)
  if not WP.db.indicators.quest or uf.isPlayer or uf.reaction == "friendly" or not uf.unit then return end
  uf.isQuest = IsQuest(uf.unit, uf.guid or uf.name or "?")
end)
WP:On("QUEST_LOG_UPDATE", function() wipe(questCache) end)

-------------------------------------------------------------------------------
-- Animaciones al golpear (por hechizo)
-------------------------------------------------------------------------------
local anims = {}
WP:On("COMBAT_LOG_EVENT_UNFILTERED", function(_, sub, srcGUID, _, _, dstGUID, dstName, _, spellId, spellName, _, amount, _, _, _, _, _, critical)
  if srcGUID ~= UnitGUID("player") or not (sub == "SPELL_DAMAGE" or sub == "RANGE_DAMAGE" or sub == "SWING_DAMAGE") then return end
  local key = sub == "SWING_DAMAGE" and "Ataque cuerpo a cuerpo" or spellName
  local cfg = WP.db.animations[key]
  if not cfg or cfg.enabled == false then return end
  local uf = WP:PlateForGUID(dstGUID, dstName)
  if not uf then return end
  for _, e in ipairs(cfg.effects or {}) do
    if not e.critOnly or critical then table.insert(anims, { uf = uf, kind = e.kind, t = GetTime(), dur = e.duration or 0.2, amount = e.amount or 1 }) end
  end
end)
local animFrame = CreateFrame("Frame")
animFrame:SetScript("OnUpdate", function()
  if #anims == 0 then return end
  local now = GetTime()
  for i = #anims, 1, -1 do
    local a = anims[i]
    local p = (now - a.t) / a.dur
    local uf = a.uf
    if p >= 1 or not WP.active[uf] then
      table.remove(anims, i)
      uf.hb:ClearAllPoints(); uf.hb:SetAllPoints(uf); uf.scriptScale = nil; if uf.flashTex then uf.flashTex:SetAlpha(0) end
    else
      local k = math.sin(p * math.pi)
      if a.kind == "sacudida" then
        uf.hb:ClearAllPoints(); uf.hb:SetPoint("TOPLEFT", uf, "TOPLEFT", math.sin(p * 40) * 3 * a.amount, 0); uf.hb:SetPoint("BOTTOMRIGHT", uf, "BOTTOMRIGHT", math.sin(p * 40) * 3 * a.amount, 0)
      elseif a.kind == "escala" then uf.scriptScale = 1 + 0.15 * a.amount * k
      elseif a.kind == "destello" then
        if not uf.flashTex then uf.flashTex = uf.hb:CreateTexture(nil, "OVERLAY", nil, 3); uf.flashTex:SetAllPoints(); uf.flashTex:SetTexture("Interface\\Buttons\\WHITE8X8"); uf.flashTex:SetBlendMode("ADD") end
        uf.flashTex:SetVertexColor(1, 1, 1); uf.flashTex:SetAlpha(0.6 * k * a.amount)
      end
    end
  end
end)

-------------------------------------------------------------------------------
-- Barra personal (vida y poder bajo el personaje)
-------------------------------------------------------------------------------
local pb
local function Personal()
  local db = WP.db.personal
  if not db.enabled then if pb then pb:Hide() end return end
  if not pb then
    pb = CreateFrame("Frame", "WargamesPL_Personal", UIParent)
    pb.hp = CreateFrame("StatusBar", nil, pb); pb.hp:SetStatusBarTexture(WP.Data.TEXTURES.Suave)
    pb.hp.bg = pb.hp:CreateTexture(nil, "BACKGROUND"); pb.hp.bg:SetAllPoints(); pb.hp.bg:SetTexture("Interface\\Buttons\\WHITE8X8"); pb.hp.bg:SetVertexColor(0, 0, 0, 0.7)
    pb.pw = CreateFrame("StatusBar", nil, pb); pb.pw:SetStatusBarTexture(WP.Data.TEXTURES.Suave)
    pb.pw.bg = pb.pw:CreateTexture(nil, "BACKGROUND"); pb.pw.bg:SetAllPoints(); pb.pw.bg:SetTexture("Interface\\Buttons\\WHITE8X8"); pb.pw.bg:SetVertexColor(0, 0, 0, 0.7)
    pb.txt = pb.hp:CreateFontString(nil, "OVERLAY"); pb.txt:SetFont("Fonts\\ARIALN.TTF", 10, "OUTLINE"); pb.txt:SetPoint("CENTER")
    pb:SetScript("OnUpdate", function(self, el)
      self.t = (self.t or 0) + el; if self.t < 0.1 then return end; self.t = 0
      local h, hm = UnitHealth("player"), UnitHealthMax("player")
      self.hp:SetMinMaxValues(0, hm); self.hp:SetValue(h)
      local cc = RAID_CLASS_COLORS[WP.class]; if cc then self.hp:SetStatusBarColor(cc.r, cc.g, cc.b) end
      self.txt:SetText(hm > 0 and ("%d%%"):format(h / hm * 100 + 0.5) or "")
      local p, pm = UnitPower("player"), UnitPowerMax("player")
      self.pw:SetMinMaxValues(0, math.max(1, pm)); self.pw:SetValue(p)
      local pc = PowerBarColor[UnitPowerType("player")]; if pc then self.pw:SetStatusBarColor(pc.r, pc.g, pc.b) end
      self:SetAlpha(InCombatLockdown() and 1 or 0.5)
    end)
  end
  pb:SetSize(db.width, db.height + (db.power and 6 or 0))
  pb:ClearAllPoints(); pb:SetPoint("CENTER", UIParent, "CENTER", 0, db.offsetY)
  pb.hp:ClearAllPoints(); pb.hp:SetPoint("TOPLEFT"); pb.hp:SetPoint("TOPRIGHT"); pb.hp:SetHeight(db.height)
  pb.pw:ClearAllPoints(); pb.pw:SetPoint("TOPLEFT", pb.hp, "BOTTOMLEFT", 0, -1); pb.pw:SetPoint("TOPRIGHT", pb.hp, "BOTTOMRIGHT", 0, -1); pb.pw:SetHeight(5)
  Shown(pb.pw, db.power)
  pb:Show()
end
WP.Personal = Personal
WP:OnLogin(Personal)
WP:Listen("PROFILE", function() if WP.db then Personal() end end)

-------------------------------------------------------------------------------
-- Variables del juego
-------------------------------------------------------------------------------
local CV = {}
WP.CVars = CV
function CV:Has(name) return GetCVar(name) ~= nil end
function CV:Get(name) return GetCVar(name) end
function CV:Set(name, v)
  if InCombatLockdown() then WP:Print("no se pueden cambiar en combate.") return end
  if GetCVar(name) == nil then return end
  SetCVar(name, v)
  WP.db.cvars.saved[name] = tostring(v)
end
-- AwesomeWotlk (solo si el cliente lo tiene)
CV.AWESOME = {
  { "nameplateDistance", "Distancia de las placas (metros)", 41, 200, 1 },
  { "nameplateStacking", "Apilar placas (-3 a 3; 0 = encima unas de otras)", -3, 3, 1 },
  { "nameplateNonTargetAlpha", "Opacidad de las que no son tu objetivo", 0, 1, 0.05 },
  { "nameplateOcclusionAlpha", "Opacidad si no están a la vista (1 = no cambia)", -1, 1, 0.05 },
  { "nameplateClampMode", "Pegar al borde de la pantalla (0 a 4)", 0, 4, 1 },
  { "nameplateMouseMode", "Clic a través y subir al pasar el ratón (0 a 8)", 0, 8, 1 },
  { "nameplatePlacement", "Altura sobre la unidad (metros)", -1, 10, 0.1 },
  { "nameplateCastBars", "Barra de lanzamiento del juego en todas (0/1)", 0, 1, 1 },
}
-- mostrar placas solas según el combate
-- Nombres del propio juego encima de las cabezas: si las placas ya ponen el nombre, salía dos veces (el blanco del
-- juego detrás del nuestro). Se apagan mientras haya placas de ese lado y se devuelven como estaban al quitarlo.
local NAMES = {
  friend = { "UnitNameFriendlyPlayerName", "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName", "UnitNameFriendlyTotemName", "UnitNameNPC" },
  enemy = { "UnitNameEnemyPlayerName", "UnitNameEnemyPetName", "UnitNameEnemyGuardianName", "UnitNameEnemyTotemName" },
}
local function GameNames()
  if InCombatLockdown() or not WP.db then return end
  local c = WP.db.cvars
  c.gameNames = c.gameNames or {}
  local orig = c.gameNames
  local want = {}
  if c.hideGameNames ~= false then
    if GetCVar("nameplateShowFriends") == "1" then for _, n in ipairs(NAMES.friend) do want[n] = true end end
    if GetCVar("nameplateShowEnemies") == "1" then for _, n in ipairs(NAMES.enemy) do want[n] = true end end
  end
  for _, list in pairs(NAMES) do
    for _, n in ipairs(list) do
      local cur = GetCVar(n)
      if cur ~= nil then
        if want[n] then
          if orig[n] == nil then orig[n] = cur end
          if cur ~= "0" then SetCVar(n, 0) end
        elseif orig[n] ~= nil then
          if cur ~= orig[n] then SetCVar(n, orig[n]) end
          orig[n] = nil
        end
      end
    end
  end
end
CV.GameNames = GameNames
local function AutoToggle(inCombat)
  local c = WP.db.cvars
  if c.autoEnemy then SetCVar("nameplateShowEnemies", (inCombat and c.enemyInCombat or (not inCombat and c.enemyOutCombat)) and 1 or 0) end
  -- si Centinela las ha encendido para sus círculos, no se apagan en combate
  local circulos = inCombat and WP.CirculosActivos and WP.CirculosActivos()
  if c.autoFriend and not circulos then SetCVar("nameplateShowFriends", (inCombat and c.friendInCombat or (not inCombat and c.friendOutCombat)) and 1 or 0) end
  if not inCombat then GameNames() end
end
-- las placas se encienden y apagan también con las teclas del juego (V, Mayús+V, Ctrl+V)
local lastF, lastE
WP:Every(1, function()
  local f, e = GetCVar("nameplateShowFriends"), GetCVar("nameplateShowEnemies")
  if f ~= lastF or e ~= lastE then lastF, lastE = f, e; GameNames() end
end)
WP:On("PLAYER_REGEN_DISABLED", function() AutoToggle(true) end)   -- este evento llega justo antes de entrar en combate
WP:On("PLAYER_REGEN_ENABLED", function() AutoToggle(false) end)
WP:OnLogin(function()
  for k, v in pairs(WP.db.cvars.saved) do if GetCVar(k) ~= nil and GetCVar(k) ~= v then SetCVar(k, v) end end
  AutoToggle(InCombatLockdown())
end)
function CV:ToggleEnemies() local v = GetCVar("nameplateShowEnemies") == "1" and 0 or 1; SetCVar("nameplateShowEnemies", v); GameNames() end
function CV:ToggleFriends() local v = GetCVar("nameplateShowFriends") == "1" and 0 or 1; SetCVar("nameplateShowFriends", v); GameNames() end
WP:Slash({ "enemigos" }, "muestra u oculta las placas enemigas", function() CV:ToggleEnemies() end)
WP:Slash({ "aliados" }, "muestra u oculta las placas aliadas", function() CV:ToggleFriends() end)
-- probar una animación desde las opciones
WP:Listen("ANIM_TEST", function(uf, cfg)
  for _, e in ipairs(cfg.effects or {}) do table.insert(anims, { uf = uf, kind = e.kind, t = GetTime(), dur = e.duration or 0.2, amount = e.amount or 1 }) end
end)
