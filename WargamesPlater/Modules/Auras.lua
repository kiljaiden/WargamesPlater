--[[ Wargames Plater - Modules/Auras.lua
     Auras en las placas.
       · Con unidad (moderno siempre; clásico si la placa es objetivo/foco/ratón): UnitAura.
       · Sin unidad (clásico): seguimiento por GUID con el registro de combate; la duración se aprende al ver el aura
         con UnitAura y se guarda (WP.global.durations).
     Filtros automáticos (tus debilitaciones, beneficios del PNJ, disipables/robables, iras, control de masas) o lista
     manual; prohibidas; fila especial (control de masas, lista propia, purgables, iras, ofensivos y defensivos);
     colores de la barra por aura; borde por tipo; color y brillo de «pandemia» (último 30 %); brillo si lo puedes
     disipar; agrupar repetidas; ordenar; máximo; y auras fantasma (las tuyas que faltan, en combate). ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util
local D = WP.Data
local M = WP.MEDIA

local A = {}
WP.Auras = A
local track = {}           -- [guid] = { [clave] = aura }
local myGUID, petGUID

-------------------------------------------------------------------------------
-- Iconos
-------------------------------------------------------------------------------
local function NewIcon(parent)
  local f = CreateFrame("Button", nil, parent)
  f:EnableMouse(false)
  f.edge = f:CreateTexture(nil, "BACKGROUND"); f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1); f.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints()
  f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate"); f.cd:SetAllPoints(); f.cd:SetReverse(true)
  f.cd.noCooldownCount = true; f.cd.noOCC = true
  local o = CreateFrame("Frame", nil, f); o:SetAllPoints(); o:SetFrameLevel(f.cd:GetFrameLevel() + 2)
  f.time = o:CreateFontString(nil, "OVERLAY"); f.time:SetPoint("CENTER", 0, 0)
  f.count = o:CreateFontString(nil, "OVERLAY"); f.count:SetPoint("BOTTOMRIGHT", 2, -1)
  f.caster = o:CreateFontString(nil, "OVERLAY"); f.caster:SetPoint("TOP", f, "BOTTOM", 0, -1)
  f.glow = f:CreateTexture(nil, "OVERLAY"); f.glow:SetTexture(M .. "Glow"); f.glow:SetBlendMode("ADD"); f.glow:SetPoint("TOPLEFT", -8, 8); f.glow:SetPoint("BOTTOMRIGHT", 8, -8); f.glow:Hide()
  f:SetScript("OnEnter", function(self)
    if not self.a then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    if self.a.unit and self.a.index then GameTooltip:SetUnitAura(self.a.unit, self.a.index, self.a.filter)
    elseif self.a.id then GameTooltip:SetHyperlink("spell:" .. self.a.id)
    else GameTooltip:AddLine(self.a.name or "?") end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return f
end

local function Row(uf, key)
  local r = CreateFrame("Frame", nil, uf)
  r:SetSize(1, 1)
  r.icons = {}
  uf[key] = r
  return r
end

WP:Listen("CREATED", function(uf) Row(uf, "auraRow1"); Row(uf, "auraRow2"); Row(uf, "specialRow") end)

WP:Listen("APPLY", function(uf, k)
  local db = WP.db.auras
  local cb = uf.cast
  uf.auraRow1:ClearAllPoints(); uf.auraRow1:SetPoint("BOTTOM", uf.hb, "TOP", 0, db.offsetY + (k.auraOffset or 0) + (k.name.show and k.name.size or 0))
  uf.auraRow2:ClearAllPoints(); uf.auraRow2:SetPoint("BOTTOM", uf.auraRow1, "TOP", 0, 2)
  uf.specialRow:ClearAllPoints(); uf.specialRow:SetPoint("LEFT", uf.hb, "RIGHT", 6, 4)
end)

-------------------------------------------------------------------------------
-- Recoger auras
-------------------------------------------------------------------------------
local function fromUnit(unit, out)
  for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
    for i = 1, 40 do
      local name, _, icon, count, dtype, dur, exp, caster, steal, _, id = UnitAura(unit, i, filter)
      if not name then break end
      if id and dur and dur > 0 then WP.global.durations[id] = dur end
      out[#out + 1] = { name = name, icon = icon, count = count or 0, dtype = dtype, duration = dur or 0, expires = exp or 0,
                        mine = caster == "player" or caster == "pet" or caster == "vehicle", byPlayer = caster and UnitIsPlayer(caster) or false,
                        caster = caster and UnitName(caster), steal = steal, id = id, debuff = filter == "HARMFUL",
                        unit = unit, index = i, filter = filter }
    end
  end
end

-- registro de combate (clásico)
WP:On("COMBAT_LOG_EVENT_UNFILTERED", function(_, sub, srcGUID, srcName, srcFlags, dstGUID, dstName, _, spellId, spellName, _, auraType, amount)
  if sub == "UNIT_DIED" then track[dstGUID] = nil return end
  if not sub:find("^SPELL_AURA") then return end
  if WP.modern then return end
  local t = track[dstGUID]
  local key = spellName .. "|" .. (srcGUID or "")
  if sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH" or sub == "SPELL_AURA_APPLIED_DOSE" or sub == "SPELL_AURA_REMOVED_DOSE" then
    t = t or {}; track[dstGUID] = t
    local a = t[key] or {}
    t[key] = a
    local _, _, icon = GetSpellInfo(spellId)
    local dur = WP.global.durations[spellId] or 0
    a.name, a.icon, a.id, a.debuff = spellName, icon, spellId, auraType == "DEBUFF"
    if sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH" then a.duration = dur; a.expires = dur > 0 and (GetTime() + dur) or 0 end
    if sub:find("DOSE") then a.count = amount or a.count end
    a.mine = srcGUID == myGUID or (petGUID and srcGUID == petGUID)
    a.byPlayer = bit.band(srcFlags or 0, 0x400) > 0
    a.caster = srcName
    a.dtype = a.dtype
  elseif sub == "SPELL_AURA_REMOVED" and t then
    t[key] = nil
  end
end)

local function fromTrack(guid, out)
  local t = guid and track[guid]
  if not t then return end
  local now = GetTime()
  for k, a in pairs(t) do
    if a.expires > 0 and a.expires < now - 1 then t[k] = nil
    else out[#out + 1] = a end
  end
end

-------------------------------------------------------------------------------
-- Filtros
-------------------------------------------------------------------------------
local function isSpecial(a, db, uf)
  local s = db.special
  if not s.enabled then return false end
  if s.list[a.name] or (a.id and s.list[a.id]) then
    if s.mine[a.name] and not a.mine then return false end
    return true
  end
  if s.cc and a.debuff and D.CC[a.name] then return true end
  if s.purge and not a.debuff and a.steal then return true end
  if s.enrage and not a.debuff and D.ENRAGE[a.name] then return true end
  if uf.isPlayer and not a.debuff then
    if s.offensive and D.OFFENSIVE[a.name] then return true end
    if s.defensive and D.DEFENSIVE[a.name] then return true end
  end
  return false
end

local function wanted(a, db, uf)
  local ban = a.debuff and db.banned.debuffs or db.banned.buffs
  if ban[a.name] or (a.id and ban[a.id]) then return false end
  local tr = a.debuff and db.tracked.debuffs or db.tracked.buffs
  if tr[a.name] or (a.id and tr[a.id]) then return true end
  if db.mode == "manual" then return false end
  local au = db.auto
  if au.hidePermanent and (a.duration or 0) == 0 and not a.mine then return false end
  if a.debuff then
    if a.mine and au.mineDebuffs then return true end
    if au.otherPlayers and a.byPlayer then return true end
    if au.cc and D.CC[a.name] then return true end
    return false
  end
  if uf.reaction == "friendly" and not au.onFriends then return a.mine end
  if au.dispellable and a.steal then return true end
  if au.enrage and D.ENRAGE[a.name] then return true end
  if au.unitBuffs and not uf.isPlayer and not a.byPlayer then return true end
  return false
end

-------------------------------------------------------------------------------
-- Pintar
-------------------------------------------------------------------------------
local function paintIcon(f, a, w, h, db, special)
  f:SetSize(w, h)
  f.a = a
  f.icon:SetTexture(a.icon)
  f.icon:SetTexCoord(0.08, 0.92, 0.08 + (1 - h / w) * 0.42, 0.92 - (1 - h / w) * 0.42)
  f.icon:SetDesaturated(a.ghost and true or false)
  f:SetAlpha(a.ghost and (db.ghost.alpha or 0.4) or (db.alpha or 1))
  local col = D.DISPEL.none
  if db.borderByType then
    if not a.debuff then col = a.steal and D.DISPEL.stealable or (D.ENRAGE[a.name] and D.DISPEL.enrage) or D.DISPEL.buff
    elseif D.CC[a.name] and special then col = D.DISPEL.cc
    else col = D.DISPEL[a.dtype or "none"] or D.DISPEL.none end
  else col = { 0, 0, 0 } end
  f.edge:SetVertexColor(col[1], col[2], col[3], 1)
  local left = a.expires and a.expires > 0 and (a.expires - GetTime()) or 0
  if db.swipe and a.duration and a.duration > 0 and a.expires > 0 then f.cd:SetCooldown(a.expires - a.duration, a.duration); f.cd:Show() else f.cd:Hide() end
  f.time:SetFont("Fonts\\ARIALN.TTF", db.timerSize or 11, "OUTLINE")
  f.count:SetFont("Fonts\\ARIALN.TTF", db.stackSize or 10, "OUTLINE")
  f.time:SetText(db.timer and left > 0 and U.Time(left, db.decimals) or "")
  local pand = a.mine and a.debuff and a.duration and a.duration > 0 and left > 0 and left <= a.duration * 0.3
  if pand and db.pandemicColor then f.time:SetTextColor(1, 0.35, 0.2) else f.time:SetTextColor(1, 1, 1) end
  f.count:SetText((a.count or 0) > 1 and a.count or "")
  local glow = (pand and db.pandemicGlow) or (db.dispelGlow and not a.debuff and a.steal)
  if glow then f.glow:SetVertexColor(pand and 1 or 0.2, pand and 0.35 or 0.6, pand and 0.2 or 1, 0.7); f.glow:Show() else f.glow:Hide() end
  f.caster:SetFont("Fonts\\ARIALN.TTF", 8, "OUTLINE")   -- la fuente antes del texto (si no: "Font not set")
  f.caster:SetText(special and WP.db.auras.special.casterName and a.caster and not a.mine and a.caster or "")
  f:EnableMouse(db.tooltip)
  f:Show()
end

local function layout(row, list, w, h, db, special)
  local n = #list
  local per = math.max(1, db.perRow or 8)
  local pad = db.padding or 2
  for i, a in ipairs(list) do
    local f = row.icons[i] or NewIcon(row)
    row.icons[i] = f
    paintIcon(f, a, w, h, db, special)
    local idx = i - 1
    local line = math.floor(idx / per)
    local col = idx % per
    local inLine = special and n or math.min(per, n - line * per)
    f:ClearAllPoints()
    if special then f:SetPoint("LEFT", row, "LEFT", idx * (w + pad), 0)
    else
      local total = inLine * w + (inLine - 1) * pad
      local x
      if db.grow == "LEFT" then x = -col * (w + pad) - w / 2
      elseif db.grow == "RIGHT" then x = col * (w + pad) + w / 2
      else x = -total / 2 + col * (w + pad) + w / 2 end
      f:SetPoint("BOTTOM", row, "BOTTOM", x, line * (h + pad + 2))
    end
  end
  for i = n + 1, #row.icons do row.icons[i]:Hide() end
end

function A:Collect(uf)
  local out = {}
  if uf.unit and UnitExists(uf.unit) then fromUnit(uf.unit, out)
  else fromTrack(uf.guid, out) end
  uf.allAuras = out
  return out
end

function A:Update(uf)
  local db = WP.db.auras
  local k = WP.db[uf.kind]
  if not db.enabled or uf.onlyNameNow then uf.auraRow1:Hide(); uf.auraRow2:Hide(); uf.specialRow:Hide(); uf.shownAuras = nil return end
  local all = self:Collect(uf)
  local r1, r2, sp = {}, {}, {}
  for _, a in ipairs(all) do
    if k.showSpecial and isSpecial(a, db, uf) then sp[#sp + 1] = a
    elseif wanted(a, db, uf) then
      if not a.debuff and db.secondRowBuffs then if k.showBuffs then r2[#r2 + 1] = a end
      elseif (a.debuff and k.showDebuffs) or (not a.debuff and k.showBuffs) then r1[#r1 + 1] = a end
    end
  end
  -- agrupar repetidas
  if db.consolidate then
    for _, list in ipairs({ r1, r2 }) do
      local seen = {}
      for i = #list, 1, -1 do
        local a = list[i]
        local s = seen[a.name]
        if s then s.count = (s.count or 1) + 1; if a.expires < s.expires then s.expires, s.duration = a.expires, a.duration end; table.remove(list, i)
        else seen[a.name] = a end
      end
    end
  end
  -- auras fantasma: las tuyas que faltan, en combate, sobre enemigos
  local gh = db.ghost
  if gh.enabled and uf.reaction ~= "friendly" and (not gh.onlyCombat or InCombatLockdown()) and (uf.isTarget or not gh.onlyTarget) then
    local mine = gh.list[WP.class] or {}
    for _, name in ipairs(mine) do
      local has = false
      for _, a in ipairs(r1) do if a.name == name and a.mine then has = true end end
      if not has then
        local nm, _, icon = GetSpellInfo(name)
        if nm then r1[#r1 + 1] = { name = nm, icon = icon, debuff = true, ghost = true, duration = 0, expires = 0, mine = true } end
      end
    end
  end
  if db.sort then
    local function s(a, b)
      if a.ghost ~= b.ghost then return not a.ghost end
      local ea, eb = (a.expires or 0) > 0 and a.expires or 1e12, (b.expires or 0) > 0 and b.expires or 1e12
      return ea < eb
    end
    table.sort(r1, s); table.sort(r2, s)
  end
  if db.max and db.max > 0 then for i = #r1, db.max + 1, -1 do table.remove(r1, i) end end
  layout(uf.auraRow1, r1, db.width, db.height, db)
  layout(uf.auraRow2, r2, db.width2, db.height2, db)
  local ss = db.special.size
  layout(uf.specialRow, sp, ss, ss, db, true)
  uf.auraRow1:Show(); uf.auraRow2:Show(); uf.specialRow:Show()
  uf.shownAuras = r1
  uf.shownAll = all
end

--- Color de la barra por aura (opciones > Auras > Colores)
function A:ColorFor(uf)
  local cols = WP.db.auras.colors
  if not next(cols) or not uf.allAuras then return end
  for _, a in ipairs(uf.allAuras) do
    local c = cols[a.name]
    if c and c.color and (not c.onlyMine or a.mine) then return c.color end
  end
end

-- cadencia: auras cada 0,25 s por placa (y al momento con UNIT_AURA)
WP:Listen("UPDATE", function(uf)
  local now = GetTime()
  if (uf.nextAura or 0) > now then
    -- solo refrescar el tiempo
    for _, row in ipairs({ uf.auraRow1, uf.auraRow2, uf.specialRow }) do
      for _, f in ipairs(row.icons) do
        if f:IsShown() and f.a and f.a.expires and f.a.expires > 0 and WP.db.auras.timer then
          local left = f.a.expires - now
          f.time:SetText(left > 0 and U.Time(left, WP.db.auras.decimals) or "")
        end
      end
    end
    return
  end
  uf.nextAura = now + 0.25
  A:Update(uf)
end)
WP:On("UNIT_AURA", function(unit)
  local uf = WP.modern and WP.byToken[unit] or WP:PlateForUnit(unit)
  if uf and WP.active[uf] then uf.nextAura = 0 end
end)
WP:Listen("REMOVED", function(uf) uf.allAuras, uf.shownAuras = nil, nil; uf.auraRow1:Hide(); uf.auraRow2:Hide(); uf.specialRow:Hide() end)
WP:OnLogin(function() myGUID = UnitGUID("player") end)
WP:On("UNIT_PET", function(u) if u == "player" then petGUID = UnitGUID("pet") end end)
