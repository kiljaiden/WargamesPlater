--[[ Wargames Plater - Modules/Cast.lua
     Barra de lanzamiento propia en cada placa.
       · Moderno: UnitCastingInfo / UnitChannelInfo de la unidad de la placa (y eventos UNIT_SPELLCAST_*).
       · Clásico: la barra del juego de la placa si está visible (valores, icono y escudo) y, para las demás,
         el registro de combate (SPELL_CAST_START por GUID o nombre único) con el tiempo del hechizo.
     Extras: color por hechizo, nombre nuevo, sonido, «importante», escudo si no se puede cortar, chispa, fundido,
     objetivo del lanzamiento, quién lo cortó, color según si tu interrupción está lista (o lo estará a tiempo)
     e icono de tu interrupción con su enfriamiento. Guarda los hechizos vistos para la lista de las opciones. ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util
local D = WP.Data
local M = WP.MEDIA

local Cast = {}
WP.Cast = Cast
local function Shown(f, on) if on then f:Show() else f:Hide() end end

-------------------------------------------------------------------------------
-- Construcción
-------------------------------------------------------------------------------
WP:Listen("CREATED", function(uf)
  local cb = CreateFrame("StatusBar", nil, uf)
  cb:SetMinMaxValues(0, 1); cb:Hide()
  cb.bg = cb:CreateTexture(nil, "BACKGROUND"); cb.bg:SetAllPoints(); cb.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
  cb.edge = cb:CreateTexture(nil, "BACKGROUND", nil, -1); cb.edge:SetPoint("TOPLEFT", -1, 1); cb.edge:SetPoint("BOTTOMRIGHT", 1, -1); cb.edge:SetTexture("Interface\\Buttons\\WHITE8X8"); cb.edge:SetVertexColor(0, 0, 0, 1)
  cb.icon = cb:CreateTexture(nil, "OVERLAY"); cb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  cb.iconEdge = cb:CreateTexture(nil, "ARTWORK"); cb.iconEdge:SetTexture("Interface\\Buttons\\WHITE8X8"); cb.iconEdge:SetVertexColor(0, 0, 0, 1)
  cb.spark = cb:CreateTexture(nil, "OVERLAY"); cb.spark:SetTexture(M .. "Spark"); cb.spark:SetBlendMode("ADD")
  cb.shield = cb:CreateTexture(nil, "OVERLAY"); cb.shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Small-Shield"); cb.shield:SetSize(18, 22); cb.shield:Hide()
  cb.name = cb:CreateFontString(nil, "OVERLAY")
  cb.time = cb:CreateFontString(nil, "OVERLAY")
  cb.target = cb:CreateFontString(nil, "OVERLAY")
  cb.flash = cb:CreateTexture(nil, "OVERLAY", nil, 2); cb.flash:SetAllPoints(); cb.flash:SetTexture("Interface\\Buttons\\WHITE8X8"); cb.flash:SetBlendMode("ADD"); cb.flash:SetAlpha(0)
  cb.kick = CreateFrame("Frame", nil, cb); cb.kick:SetSize(16, 16)
  cb.kick.icon = cb.kick:CreateTexture(nil, "ARTWORK"); cb.kick.icon:SetAllPoints(); cb.kick.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  cb.kick.cd = CreateFrame("Cooldown", nil, cb.kick, "CooldownFrameTemplate"); cb.kick.cd:SetAllPoints(); cb.kick:Hide()
  uf.cast = cb
  cb.uf = uf
  cb:SetScript("OnUpdate", function(self, el) Cast:Tick(self, el) end)
end)

WP:Listen("APPLY", function(uf, k)
  local cb = uf.cast
  local c = WP.db.cast
  cb:ClearAllPoints()
  cb:SetPoint("TOPLEFT", uf.hb, "BOTTOMLEFT", 0, -(3 + (k.castOffset or 0)))
  cb:SetPoint("TOPRIGHT", uf.hb, "BOTTOMRIGHT", 0, -(3 + (k.castOffset or 0)))
  cb:SetHeight(k.castHeight or 10)
  cb:SetStatusBarTexture(D.TEXTURES[c.texture] or D.TEXTURES.Suave)
  local bg = c.bgColor; cb.bg:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 0.9)
  local s = (k.castHeight or 10) + (uf.onlyName and 0 or k.height) + 3
  cb.icon:SetSize(s, s); cb.icon:ClearAllPoints()
  if c.iconSide == "RIGHT" then cb.icon:SetPoint("BOTTOMLEFT", cb, "BOTTOMRIGHT", 2, 0) else cb.icon:SetPoint("BOTTOMRIGHT", cb, "BOTTOMLEFT", -2, 0) end
  cb.iconEdge:SetPoint("TOPLEFT", cb.icon, -1, 1); cb.iconEdge:SetPoint("BOTTOMRIGHT", cb.icon, 1, -1)
  cb.spark:SetSize(c.sparkWidth or 10, (k.castHeight or 10) * 2.2)
  local sc = c.sparkColor; cb.spark:SetVertexColor(sc[1], sc[2], sc[3], sc[4] or 0.9)
  cb.shield:ClearAllPoints(); cb.shield:SetPoint("CENTER", cb.icon, "CENTER", 0, 0)
  U.Font(cb.name, k.spellName); U.Anchor(cb.name, cb, k.spellName.anchor)
  U.Font(cb.time, k.castTime); U.Anchor(cb.time, cb, k.castTime.anchor)
  U.Font(cb.target, k.castTarget); U.Anchor(cb.target, cb, k.castTarget.anchor)
  cb.kick:SetSize(c.cdIconSize or 16, c.cdIconSize or 16); cb.kick:ClearAllPoints(); cb.kick:SetPoint("LEFT", cb, "RIGHT", 3, 0)
end)

-------------------------------------------------------------------------------
-- Estado del lanzamiento de una placa: uf.castInfo = { name, icon, start, finish, channel, noInt, source }
-------------------------------------------------------------------------------
local function Allowed(uf)
  local c = WP.db.cast
  if not c.enabled then return false end
  local k = WP.db[uf.kind]
  if k and k.castShow == false then return false end
  if uf.reaction == "friendly" and c.hideFriendly then return false end
  if uf.reaction ~= "friendly" and c.hideEnemy then return false end
  return true
end

local lastSound = {}
function Cast:Start(uf, info)
  if not Allowed(uf) then return end
  uf.castInfo = info
  uf.castEnd = nil
  local cb = uf.cast
  local rule = info.name and WP.db.castColors[info.name]
  if rule and rule.enabled == false then rule = nil end
  info.rule = rule
  cb.name:SetText((rule and rule.rename and rule.rename ~= "") and rule.rename or (info.name or ""))
  cb.icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  Shown(cb.icon, WP.db.cast.icon); Shown(cb.iconEdge, WP.db.cast.icon)
  Shown(cb.shield, WP.db.cast.shield and info.noInt)
  cb.target:SetText("")
  cb:SetAlpha(1); cb.flash:SetAlpha(0)
  cb:Show()
  -- sonido por hechizo
  if rule and rule.audio and rule.audio ~= "" and GetTime() - (lastSound[info.name] or 0) > 0.5 then
    lastSound[info.name] = GetTime()
    PlaySoundFile(rule.audio, WP.db.cast.audioChannel)
  end
  -- guardar el hechizo para la lista de colores
  if info.name then
    local sc = WP.global.spellCache
    if not sc[info.name] then sc[info.name] = { icon = info.icon, npc = uf.name, zone = GetRealZoneText() or "", id = info.id } end
  end
  WP:Fire("CAST_START", uf, info)
end

function Cast:Stop(uf, how, author)
  local cb = uf.cast
  if not uf.castInfo then return end
  local c = WP.db.cast
  local info = uf.castInfo
  uf.castInfo = nil
  if how == "interrupted" then
    cb:SetStatusBarColor(c.interrupted[1], c.interrupted[2], c.interrupted[3])
    cb:SetValue(1)
    cb.name:SetText(author and c.interruptAuthor and ("Cortado por " .. author) or "Cortado")
    cb.time:SetText("")
    if c.interruptAnim then cb.flash:SetVertexColor(1, 0.3, 0.3); cb.flash:SetAlpha(0.8) end
    uf.castEnd = { t = GetTime(), hold = 0.9 }
  elseif how == "finished" then
    cb:SetStatusBarColor(c.finished[1], c.finished[2], c.finished[3]); cb:SetValue(1)
    uf.castEnd = { t = GetTime(), hold = 0 }
  else
    uf.castEnd = { t = GetTime(), hold = 0 }
  end
  cb.spark:Hide(); cb.kick:Hide()
  if not c.fade then cb:Hide(); uf.castEnd = nil end
  WP:Fire("CAST_STOP", uf, info, how)
end

-------------------------------------------------------------------------------
-- Cada fotograma
-------------------------------------------------------------------------------
local function KickColor(uf, info, remain)
  local c = WP.db.cast
  local k = D.INTERRUPTS[WP.class]
  if not c.interruptReadyColors or not k or info.noInt or uf.reaction == "friendly" then return end
  local name = GetSpellInfo(k[1])
  if not name or not GetSpellInfo(name) then return end
  local start, dur = GetSpellCooldown(name)
  if not start or start == 0 or dur <= 1.5 then return end
  local left = start + dur - GetTime()
  if left <= 0 then return end
  if left < remain then return c.readyInTime end
  return c.notReady
end

function Cast:Tick(cb, el)
  local uf = cb.uf
  local c = WP.db and WP.db.cast
  if not c then return end
  local now = GetTime()
  if uf.castEnd then
    local e = uf.castEnd
    local t = now - e.t - e.hold
    if cb.flash:GetAlpha() > 0 then cb.flash:SetAlpha(math.max(0, cb.flash:GetAlpha() - el * 3)) end
    if t >= 0 then
      local a = 1 - t / math.max(0.05, c.fadeTime or 0.35)
      if a <= 0 then cb:Hide(); uf.castEnd = nil else cb:SetAlpha(a) end
    end
    return
  end
  local info = uf.castInfo
  if not info then cb:Hide() return end
  local dur = info.finish - info.start
  local prog = dur > 0 and (now - info.start) / dur or 1
  if prog >= 1.05 and info.source ~= "blizzard" then self:Stop(uf, "finished") return end
  prog = math.min(1, math.max(0, prog))
  local v = info.channel and (1 - prog) or prog
  cb:SetValue(v)
  local remain = math.max(0, info.finish - now)
  local k = WP.db[uf.kind] or WP.db.enemynpc
  if k.castTime.show then
    cb.time:SetText(k.castTime.format == "total" and ("%.1f / %.1f"):format(now - info.start, dur) or ("%.1f"):format(remain))
  else cb.time:SetText("") end
  -- color
  local col
  if info.rule and info.rule.color then col = info.rule.color
  elseif info.rule and info.rule.important then col = c.important
  elseif info.noInt then col = c.noInterrupt
  elseif info.channel then col = c.channel
  else col = c.color end
  local kc = KickColor(uf, info, remain)
  if kc and not (info.rule and info.rule.color) then col = kc end
  cb:SetStatusBarColor(col[1], col[2], col[3])
  if info.rule and info.rule.important then cb.flash:SetVertexColor(1, 1, 1); cb.flash:SetAlpha(0.15 + 0.15 * math.abs(math.sin(now * 8))) end
  -- chispa
  if c.spark then
    cb.spark:ClearAllPoints(); cb.spark:SetPoint("CENTER", cb, "LEFT", cb:GetWidth() * v, 0); cb.spark:Show()
  else cb.spark:Hide() end
  -- objetivo del lanzamiento
  if k.castTarget.show and uf.unit and UnitExists(uf.unit .. "target") then
    local tn = UnitName(uf.unit .. "target")
    local _, cl = UnitClass(uf.unit .. "target")
    cb.target:SetText((cl and RAID_CLASS_COLORS[cl] and U.Hex({ RAID_CLASS_COLORS[cl].r, RAID_CLASS_COLORS[cl].g, RAID_CLASS_COLORS[cl].b }) or "") .. (tn or "") .. "|r")
  end
  -- icono de tu interrupción
  local ki = D.INTERRUPTS[WP.class]
  if c.cdIcon and ki and not info.noInt and uf.reaction ~= "friendly" then
    local name, _, icon = GetSpellInfo(ki[1])
    if name and GetSpellInfo(name) then
      cb.kick.icon:SetTexture(icon)
      local s, d = GetSpellCooldown(name)
      if s and s > 0 and d > 1.5 then cb.kick.cd:SetCooldown(s, d); cb.kick.icon:SetDesaturated(true) else cb.kick.icon:SetDesaturated(false); cb.kick.cd:Hide() end
      cb.kick:Show()
    else cb.kick:Hide() end
  else cb.kick:Hide() end
end

-------------------------------------------------------------------------------
-- Fuentes de información
-------------------------------------------------------------------------------
-- 1) unidad (moderno, o clásico cuando la placa es objetivo/foco/ratón)
function Cast:FromUnit(uf)
  local unit = uf.unit
  if not unit or not UnitExists(unit) then return false end
  local name, _, _, icon, st, en, _, _, noInt = UnitCastingInfo(unit)
  local channel = false
  if not name then name, _, _, icon, st, en, _, noInt = UnitChannelInfo(unit); channel = name and true end
  if not name then
    if uf.castInfo and uf.castInfo.source == "unit" then self:Stop(uf, "finished") end
    return true
  end
  local info = uf.castInfo
  if info and info.name == name and info.source == "unit" and math.abs(info.start - st / 1000) < 0.05 then
    info.finish = en / 1000; info.noInt = noInt
    return true
  end
  self:Start(uf, { name = name, icon = icon, start = st / 1000, finish = en / 1000, channel = channel, noInt = noInt, source = "unit" })
  return true
end

-- 2) barra del juego (clásico)
function Cast:FromBlizzard(uf)
  local bcb = uf.b.cb
  if not bcb or not bcb:IsShown() then
    if uf.castInfo and uf.castInfo.source == "blizzard" then self:Stop(uf, "finished") end
    return false
  end
  local v = bcb:GetValue()
  local mn, mx = bcb:GetMinMaxValues()
  local now = GetTime()
  local info = uf.castInfo
  local channel = info and info.channel
  -- la barra del juego cuenta segundos: inicio y final a partir de valor y máximo
  local finish = now + (channel and (v - mn) or (mx - v))
  local start = finish - (mx - mn)
  if info and (info.source == "blizzard" or info.source == "log") then
    info.start, info.finish, info.source = start, finish, "blizzard"
    info.noInt = uf.b.cbShield and uf.b.cbShield:IsShown() or false
    return true
  end
  local pending = Cast.pendingName[uf]
  self:Start(uf, { name = pending and pending.name, icon = uf.b.cbIcon and uf.b.cbIcon:GetTexture(), start = start, finish = finish,
                   channel = pending and pending.channel or false, noInt = uf.b.cbShield and uf.b.cbShield:IsShown() or false, source = "blizzard" })
  return true
end
Cast.pendingName = setmetatable({}, { __mode = "k" })

WP:Listen("UPDATE", function(uf)
  if not uf.cast then return end
  if Cast:FromUnit(uf) then return end
  if not WP.modern then Cast:FromBlizzard(uf) end
end)
WP:Listen("BLIZZ_CAST", function(uf) if WP.active[uf] and not WP.modern then Cast:FromBlizzard(uf) end end)
WP:Listen("REMOVED", function(uf) uf.castInfo = nil; uf.castEnd = nil; uf.cast:Hide() end)

-- eventos de lanzamiento por unidad (moderno: nameplateN; clásico: target/focus/mouseover)
local function byUnit(unit)
  if WP.modern then return WP.byToken[unit] or (unit:find("^nameplate") and nil) or WP:PlateForUnit(unit) end
  return WP:PlateForUnit(unit)
end
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE",
                     "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
  WP:On(e, function(unit) local uf = unit and byUnit(unit); if uf and WP.active[uf] then Cast:FromUnit(uf) end end)
end
for _, e in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED" }) do
  WP:On(e, function(unit) local uf = unit and byUnit(unit); if uf and uf.castInfo and uf.castInfo.source == "unit" then Cast:Stop(uf, "finished") end end)
end
WP:On("UNIT_SPELLCAST_INTERRUPTED", function(unit)
  local uf = unit and byUnit(unit)
  if uf and uf.castInfo then Cast:Stop(uf, "interrupted", uf.lastInterrupter) end
end)

-- 3) registro de combate: nombre del hechizo, lanzamientos sin barra del juego y quién corta
WP:On("COMBAT_LOG_EVENT_UNFILTERED", function(_, sub, srcGUID, srcName, srcFlags, dstGUID, dstName, _, spellId, spellName)
  if sub == "SPELL_INTERRUPT" then
    local uf = WP:PlateForGUID(dstGUID, dstName)
    if uf then
      uf.lastInterrupter = srcName
      if uf.castInfo then Cast:Stop(uf, "interrupted", srcName) end
    end
    return
  end
  if sub ~= "SPELL_CAST_START" and sub ~= "SPELL_CAST_SUCCESS" and sub ~= "SPELL_CAST_FAILED" then return end
  local uf = WP:PlateForGUID(srcGUID, srcName)
  if not uf or not WP.active[uf] then return end
  if sub == "SPELL_CAST_START" then
    local name, _, icon, _, _, _, castTime = GetSpellInfo(spellId)
    Cast.pendingName[uf] = { name = spellName, t = GetTime() }
    if uf.castInfo then
      if not uf.castInfo.name then uf.castInfo.name = spellName; Cast:Start(uf, uf.castInfo) end
      return
    end
    if WP.modern or (uf.unit and UnitExists(uf.unit)) or (uf.b.cb and uf.b.cb:IsShown()) then return end
    if not WP.db.cast.combatLogCasts then return end
    local ct = (castTime or 0) / 1000
    if ct <= 0 then return end
    Cast:Start(uf, { name = spellName, id = spellId, icon = icon, start = GetTime(), finish = GetTime() + ct, channel = false, noInt = false, source = "log" })
  elseif uf.castInfo and uf.castInfo.source == "log" and uf.castInfo.name == spellName then
    Cast:Stop(uf, sub == "SPELL_CAST_SUCCESS" and "finished" or "failed")
  end
end)
