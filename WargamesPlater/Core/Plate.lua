--[[ Wargames Plater - Core/Plate.lua
     Dibujo de cada placa: barra de vida (con animación y fundido de color), borde, fondo, nombre, vida, nivel,
     marca de banda, icono de élite/raro/jefe/clase, misión, objetivo (resalte, flechas y brillo), ratón, foco,
     amenaza (color, brillo y destello), ejecución, «solo nombre», opacidad (objetivo, alcance, fuera de combate)
     y escala. Prioridad de color: script > aura > PNJ > amenaza > foco > tipo de unidad > no tuyo > clase > reacción. ]]
local _, ns = ...
local WP = ns.WP
local U = WP.Util
local D = WP.Data
local M = WP.MEDIA
local WHITE = "Interface\\Buttons\\WHITE8X8"

local Plate = {}
-- SetShown no existe en 3.3.5
local function Shown(f, on) if on then f:Show() else f:Hide() end end
WP.Plate = Plate

local function tex(parent, layer, path, sub)
  local t = parent:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(path or WHITE)
  return t
end

-------------------------------------------------------------------------------
-- Construcción (una vez por placa del juego)
-------------------------------------------------------------------------------
function Plate:Build(uf)
  uf:SetSize(130, 12)
  uf:SetPoint("CENTER", uf.plate, "CENTER", 0, 0)
  local hb = CreateFrame("StatusBar", nil, uf)
  hb:SetAllPoints(uf)
  hb:SetMinMaxValues(0, 1)
  hb.bg = tex(hb, "BACKGROUND"); hb.bg:SetAllPoints()
  -- borde de 1 px
  hb.edge = {}
  for i = 1, 4 do hb.edge[i] = tex(hb, "OVERLAY", nil, 7) end
  hb.edge[1]:SetPoint("TOPLEFT", -1, 1); hb.edge[1]:SetPoint("TOPRIGHT", 1, 1)
  hb.edge[2]:SetPoint("BOTTOMLEFT", -1, -1); hb.edge[2]:SetPoint("BOTTOMRIGHT", 1, -1)
  hb.edge[3]:SetPoint("TOPLEFT", -1, 1); hb.edge[3]:SetPoint("BOTTOMLEFT", -1, -1)
  hb.edge[4]:SetPoint("TOPRIGHT", 1, 1); hb.edge[4]:SetPoint("BOTTOMRIGHT", 1, -1)
  -- ejecución: zona marcada a la izquierda
  hb.exec = tex(hb, "ARTWORK", nil, 2); hb.exec:SetPoint("TOPLEFT"); hb.exec:SetPoint("BOTTOMLEFT"); hb.exec:Hide()
  hb.execLine = tex(hb, "OVERLAY"); hb.execLine:SetWidth(1); hb.execLine:SetPoint("TOP"); hb.execLine:SetPoint("BOTTOM"); hb.execLine:Hide()
  -- ratón y foco
  hb.hover = tex(hb, "OVERLAY", nil, 1); hb.hover:SetAllPoints(); hb.hover:SetBlendMode("ADD"); hb.hover:Hide()
  hb.focus = tex(hb, "OVERLAY", D.HIGHLIGHTS.Rayas, 2); hb.focus:SetAllPoints(); hb.focus:SetBlendMode("ADD"); hb.focus:Hide()
  uf.hb = hb

  -- objetivo: resalte bajo la barra, brillo alrededor y flechas a los lados
  uf.selHL = tex(uf, "BACKGROUND", D.HIGHLIGHTS.Brillo, -6); uf.selHL:SetBlendMode("ADD"); uf.selHL:Hide()
  uf.selGlow = tex(uf, "BACKGROUND", M .. "Glow", -7); uf.selGlow:SetBlendMode("ADD"); uf.selGlow:Hide()
  uf.arrowL = tex(uf, "OVERLAY", M .. "Arrow"); uf.arrowL:SetSize(14, 14); uf.arrowL:SetPoint("RIGHT", hb, "LEFT", -3, 0); uf.arrowL:Hide()
  uf.arrowR = tex(uf, "OVERLAY", M .. "Arrow"); uf.arrowR:SetSize(14, 14); uf.arrowR:SetPoint("LEFT", hb, "RIGHT", 3, 0); uf.arrowR:SetTexCoord(1, 0, 0, 1); uf.arrowR:Hide()
  -- amenaza: brillo de color detrás de la barra
  uf.aggro = tex(uf, "BACKGROUND", M .. "Glow", -8); uf.aggro:SetBlendMode("ADD"); uf.aggro:Hide()
  uf.aggro:SetPoint("TOPLEFT", hb, "TOPLEFT", -14, 10); uf.aggro:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", 14, -10)

  -- textos
  local over = CreateFrame("Frame", nil, uf)
  over:SetAllPoints(hb); over:SetFrameLevel(hb:GetFrameLevel() + 5)
  uf.over = over
  uf.nameText = over:CreateFontString(nil, "OVERLAY")
  uf.hpText = over:CreateFontString(nil, "OVERLAY")
  uf.levelText = over:CreateFontString(nil, "OVERLAY")
  -- iconos
  uf.raid = over:CreateTexture(nil, "OVERLAY"); uf.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons"); uf.raid:Hide()
  uf.kindIcon = over:CreateTexture(nil, "OVERLAY"); uf.kindIcon:Hide()
  uf.quest = over:CreateTexture(nil, "OVERLAY"); uf.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon"); uf.quest:SetSize(14, 14); uf.quest:Hide()

  uf.anim = { hp = 0, cur = nil, r = 1, g = 1, b = 1, tr = 1, tg = 1, tb = 1 }
end

-------------------------------------------------------------------------------
-- Aplicar opciones (al aparecer la placa o al cambiar ajustes)
-------------------------------------------------------------------------------
function Plate:Cfg(uf) return WP.db[uf.kind or "enemynpc"] end

function Plate:Apply(uf)
  local db, g = WP.db, WP.db.general
  local k = self:Cfg(uf)
  -- tipo de placa apagado: se ve la del juego
  if k.enabled == false then WP.ShowBlizzard(uf.b); uf:Hide(); uf.disabled = true; return end
  if uf.disabled then WP.HideBlizzard(uf.b); uf.disabled = nil end
  uf:Show()
  local hb = uf.hb
  local npc = WP.Colors and WP.Colors:Npc(uf)
  local scale = (k.scale or 1) * (g.globalScale or 1) * (npc and npc.scale or 1)
  uf.baseScale = scale
  uf:SetScale(scale)
  uf:ClearAllPoints(); uf:SetPoint("CENTER", uf.plate, "CENTER", 0, g.offsetY or 0)
  uf.onlyName = k.onlyName or (npc and npc.onlyName) or false
  uf:SetSize(k.width, k.height)
  local tx = D.TEXTURES[g.texture] or D.TEXTURES.Suave
  hb:SetStatusBarTexture(tx)
  local bgt = hb:GetStatusBarTexture(); if bgt then bgt:SetDrawLayer("ARTWORK", 1) end
  hb.bg:SetTexture(D.TEXTURES[g.bgTexture] or WHITE)
  local bc = g.bgColor; hb.bg:SetVertexColor(bc[1], bc[2], bc[3], bc[4] or 0.85)
  local ec = g.borderColor
  for _, e in ipairs(hb.edge) do e:SetVertexColor(ec[1], ec[2], ec[3], ec[4] or 1); Shown(e, g.border) end
  hb.edge[1]:SetHeight(g.borderSize or 1); hb.edge[2]:SetHeight(g.borderSize or 1); hb.edge[3]:SetWidth(g.borderSize or 1); hb.edge[4]:SetWidth(g.borderSize or 1)
  -- textos
  U.Font(uf.nameText, k.name); U.Anchor(uf.nameText, hb, k.name.anchor)
  U.Font(uf.hpText, k.health); U.Anchor(uf.hpText, hb, k.health.anchor)
  U.Font(uf.levelText, k.level); U.Anchor(uf.levelText, hb, k.level.anchor)
  -- iconos
  local ind = db.indicators
  uf.raid:SetSize(ind.raidMarkSize, ind.raidMarkSize); U.Anchor(uf.raid, hb, ind.raidMarkAnchor)
  uf.kindIcon:SetSize(ind.size, ind.size); U.Anchor(uf.kindIcon, hb, ind.anchor)
  uf.quest:ClearAllPoints(); uf.quest:SetPoint("LEFT", uf.nameText, "RIGHT", 1, 0)
  -- objetivo
  local t = db.target
  uf.selHL:SetTexture(D.HIGHLIGHTS[t.highlightTexture] or D.HIGHLIGHTS.Brillo)
  uf.selHL:ClearAllPoints(); uf.selHL:SetPoint("TOPLEFT", hb, "TOPLEFT", -12, 8); uf.selHL:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", 12, -8)
  uf.selGlow:ClearAllPoints(); uf.selGlow:SetPoint("TOPLEFT", hb, "TOPLEFT", -22, 16); uf.selGlow:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", 22, -16)
  local fc = t.focusColor; hb.focus:SetTexture(D.HIGHLIGHTS[t.focusTexture] or D.HIGHLIGHTS.Rayas); hb.focus:SetVertexColor(fc[1], fc[2], fc[3], 0.35)
  local ex = db.execute.color; hb.exec:SetVertexColor(ex[1], ex[2], ex[3], db.execute.alpha or 0.35); hb.execLine:SetVertexColor(ex[1], ex[2], ex[3], 0.9)
  -- «solo nombre»
  self:OnlyName(uf, uf.onlyName)
  WP:Fire("APPLY", uf, k)
end




function Plate:OnlyName(uf, on)
  local k = self:Cfg(uf)
  uf.onlyNameNow = on
  Shown(uf.hb, not on)
  if on then
    uf.nameText:SetParent(uf); uf.nameText:ClearAllPoints(); uf.nameText:SetPoint("CENTER", uf, "CENTER", 0, 0)
    do local f, s = U.Letra(k.name, 1); uf.nameText:SetFont(f, s, k.name.outline) end
  else
    uf.nameText:SetParent(uf.over); U.Font(uf.nameText, k.name); U.Anchor(uf.nameText, uf.hb, k.name.anchor)
  end
end

-------------------------------------------------------------------------------
-- Colores
-------------------------------------------------------------------------------
function Plate:Color(uf)
  local db = WP.db
  local c = db.colors
  if uf.scriptColor then return uf.scriptColor end
  if db.colors.override and uf.reaction ~= "friendly" then return c.overrideColor end
  local ac = WP.Auras and WP.Auras.ColorFor and WP.Auras:ColorFor(uf)
  if ac and not (db.threat.enabled and uf.threatBad) then return ac end
  local npc = WP.Colors and WP.Colors:Npc(uf)
  if npc and npc.color and npc.enabled ~= false then return npc.color end
  if uf.threatColor then return uf.threatColor end
  if c.useFocus and uf.isFocus then return c.focus end
  if uf.tapped then return c.tapped end
  if c.unitType.enabled and uf.kind == "enemynpc" then
    if uf.classification == "boss" then return c.unitType.boss end
    if uf.classification == "elite" or uf.classification == "rareelite" then return c.unitType.elite end
    if uf.classification == "trivial" or uf.classification == "minus" then return c.unitType.trivial end
  end
  if uf.isPlayer and uf.class then
    local useClass = (uf.reaction == "friendly" and c.classFriend) or (uf.reaction ~= "friendly" and c.classEnemy)
    if useClass and RAID_CLASS_COLORS[uf.class] then local cc = RAID_CLASS_COLORS[uf.class]; return { cc.r, cc.g, cc.b } end
  end
  if uf.reaction == "friendly" then return uf.isPlayer and c.friendlyPlayer or c.friendly end
  if uf.reaction == "neutral" then return c.neutral end
  return c.hostile
end

-------------------------------------------------------------------------------
-- Actualización (cada décima)
-------------------------------------------------------------------------------
local function HPText(uf, k)
  local hp, mx = uf.hp or 0, uf.hpMax or 0
  if mx <= 0 then return "" end
  local pct = hp / mx * 100
  local f = k.health.format
  local p = k.health.decimals and ("%.1f%%"):format(pct) or ("%d%%"):format(pct + 0.5)
  if f == "value" then return U.Num(hp)
  elseif f == "both" then return U.Num(hp) .. " · " .. p
  elseif f == "deficit" then return hp < mx and ("-" .. U.Num(mx - hp)) or ""
  elseif f == "valuemax" then return U.Num(hp) .. " / " .. U.Num(mx) end
  return p
end

function Plate:Update(uf, full)
  local db = WP.db
  local k = self:Cfg(uf)
  local hb = uf.hb
  -- «solo nombre» fuera de combate para aliados
  local npcRule = WP.Colors and WP.Colors:Npc(uf)
  local wantOnly = k.onlyName or (k.onlyNameOOC and not InCombatLockdown()) or (npcRule and npcRule.onlyName) or false
  if wantOnly ~= uf.onlyNameNow then self:OnlyName(uf, wantOnly) end
  -- vida
  local mx = uf.hpMax or 0
  local frac = mx > 0 and (uf.hp or 0) / mx or 0
  uf.anim.target = frac
  if not db.general.healthAnim or full or not uf.anim.cur then uf.anim.cur = frac; hb:SetValue(frac) end
  -- color
  local c = self:Color(uf)
  local a = uf.anim
  a.tr, a.tg, a.tb = c[1], c[2], c[3]
  if not db.general.colorLerp or full then a.r, a.g, a.b = c[1], c[2], c[3]; hb:SetStatusBarColor(c[1], c[2], c[3]) end
  -- textos
  local name = uf.name or ""
  local npc = WP.Colors and WP.Colors:Npc(uf)
  if npc and npc.rename and npc.rename ~= "" then name = npc.rename end
  uf.nameText:SetText(U.ShortName(name))
  if uf.onlyNameNow and uf.isPlayer and uf.class and RAID_CLASS_COLORS[uf.class] then local cc = RAID_CLASS_COLORS[uf.class]; uf.nameText:SetTextColor(cc.r, cc.g, cc.b)
  elseif not uf.onlyNameNow then local nc = k.name.color; uf.nameText:SetTextColor(nc[1], nc[2], nc[3]) end
  Shown(uf.nameText, k.name.show or uf.onlyNameNow)
  local showHP = k.health.show and not uf.onlyNameNow and (k.health.showOOC or InCombatLockdown() or frac < 1)
  uf.hpText:SetText(showHP and HPText(uf, k) or "")
  if k.level.show and not uf.onlyNameNow and uf.level then
    local lvl = uf.level
    if lvl == -1 or uf.classification == "boss" then uf.levelText:SetText("??"); uf.levelText:SetTextColor(1, 0.2, 0.2)
    else
      uf.levelText:SetText(lvl .. ((uf.classification == "elite" or uf.classification == "rareelite") and "+" or ""))
      local q = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
      if q then uf.levelText:SetTextColor(q.r, q.g, q.b) end
    end
    uf.levelText:SetAlpha(k.level.alpha or 1)
  else uf.levelText:SetText("") end
  -- marca de banda
  local ind = db.indicators
  if ind.raidMark and uf.raidIcon then
    local i = uf.raidIcon - 1
    uf.raid:SetTexCoord((i % 4) / 4, (i % 4 + 1) / 4, math.floor(i / 4) / 4, (math.floor(i / 4) + 1) / 4)
    uf.raid:Show()
  else uf.raid:Hide() end
  -- icono de tipo
  local icon, coords
  if uf.classification == "boss" and ind.boss then icon = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
  elseif (uf.classification == "rare" or uf.classification == "rareelite") and ind.rare then icon = "Interface\\Tooltips\\EliteNameplateIcon"; coords = true
  elseif uf.classification == "elite" and ind.elite then icon = "Interface\\Tooltips\\EliteNameplateIcon"
  elseif uf.isPlayer and uf.class and ((uf.reaction ~= "friendly" and ind.enemyClass) or (uf.reaction == "friendly" and ind.friendClass)) then
    icon = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
  end
  if icon and not uf.onlyNameNow then
    uf.kindIcon:SetTexture(icon)
    if icon:find("Classes") and CLASS_ICON_TCOORDS[uf.class] then uf.kindIcon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[uf.class])) else uf.kindIcon:SetTexCoord(0, 1, 0, 1) end
    if coords then uf.kindIcon:SetVertexColor(0.75, 0.85, 1) else uf.kindIcon:SetVertexColor(1, 1, 1) end
    uf.kindIcon:Show()
  else uf.kindIcon:Hide() end
  Shown(uf.quest, ind.quest and uf.isQuest and not uf.onlyNameNow or false)
  -- objetivo, ratón, foco
  local t = db.target
  local isT = uf.isTarget
  Shown(uf.selHL, t.highlight and isT and not uf.onlyNameNow)
  if uf.selHL:IsShown() then local hc = t.highlightColor; uf.selHL:SetVertexColor(hc[1], hc[2], hc[3], t.highlightAlpha) end
  Shown(uf.selGlow, t.glow and isT and not uf.onlyNameNow)
  if uf.selGlow:IsShown() then local gc = t.glowColor; uf.selGlow:SetVertexColor(gc[1], gc[2], gc[3], 0.35) end
  Shown(uf.arrowL, t.arrows and isT); Shown(uf.arrowR, t.arrows and isT)
  if t.arrows and isT then local ac = t.arrowsColor; uf.arrowL:SetVertexColor(ac[1], ac[2], ac[3]); uf.arrowR:SetVertexColor(ac[1], ac[2], ac[3]) end
  Shown(hb.hover, t.hover and uf.isMouse and not isT)
  if hb.hover:IsShown() then hb.hover:SetVertexColor(1, 1, 1, t.hoverAlpha) end
  Shown(hb.focus, t.focusIndicator and uf.isFocus)
  -- ejecución
  local ex = db.execute
  local cut = ex.auto and (D.EXECUTE[WP.class] or 20) or ex.percent
  local inExec = ex.enabled and uf.reaction ~= "friendly" and mx > 0 and frac * 100 <= cut
  if ex.enabled and uf.reaction ~= "friendly" and not uf.onlyNameNow then
    local w = hb:GetWidth() * cut / 100
    hb.exec:SetWidth(math.max(1, w)); hb.exec:Show()
    hb.execLine:ClearAllPoints(); hb.execLine:SetPoint("TOP", hb, "TOPLEFT", w, 0); hb.execLine:SetPoint("BOTTOM", hb, "BOTTOMLEFT", w, 0); hb.execLine:Show()
  else hb.exec:Hide(); hb.execLine:Hide() end
  uf.inExecute = inExec
  if inExec and ex.colorBar then local ec = ex.color; a.tr, a.tg, a.tb = ec[1], ec[2], ec[3] end
  -- amenaza: brillo
  local th = db.threat
  if th.enabled and th.glow and uf.threatGlowColor and not uf.onlyNameNow then
    local gc = uf.threatGlowColor
    uf.aggro:SetVertexColor(gc[1], gc[2], gc[3], 0.55); uf.aggro:Show()
  else uf.aggro:Hide() end
  -- opacidad
  local alpha = 1
  local hasTarget = UnitExists("target")
  if hasTarget and not isT and (not t.nonTargetCombatOnly or InCombatLockdown()) then alpha = t.nonTargetAlpha end
  if t.rangeEnabled and uf.outOfRange and not isT then alpha = math.min(alpha, t.rangeAlpha) end
  if t.notAffectingCombat and InCombatLockdown() and uf.unit and not UnitAffectingCombat(uf.unit) and not isT then alpha = math.min(alpha, t.notAffectingAlpha) end
  if uf.scriptAlpha then alpha = uf.scriptAlpha end
  -- Centinela encendió las aliadas solo para sus círculos: se ven las de quien lleva marca
  if uf.reaction == "friendly" and not isT and WP.OcultaAliado and WP.OcultaAliado(uf.name) then alpha = 0 end
  uf:SetAlpha(alpha)
  -- escala y capa
  local sc = (uf.baseScale or 1) * (isT and (t.scale or 1) or 1) * (uf.scriptScale or 1)
  if math.abs((uf:GetScale() or 1) - sc) > 0.001 then uf:SetScale(sc) end
  uf:SetFrameLevel(uf.plate:GetFrameLevel() + (isT and 20 or 2))
end

-------------------------------------------------------------------------------
-- Animación (cada fotograma): vida suave, fundido de color y destello de amenaza
-------------------------------------------------------------------------------
function Plate:Animate(uf, el)
  local a = uf.anim
  local hb = uf.hb
  local db = WP.db.general
  if db.healthAnim and a.target and a.cur and math.abs(a.cur - a.target) > 0.0005 then
    local step = el / math.max(0.05, db.animTime or 0.2)
    a.cur = a.cur + (a.target - a.cur) * math.min(1, step * 3)
    hb:SetValue(a.cur)
  end
  if db.colorLerp and (math.abs(a.r - a.tr) + math.abs(a.g - a.tg) + math.abs(a.b - a.tb)) > 0.01 then
    local s = math.min(1, el * 10)
    a.r, a.g, a.b = a.r + (a.tr - a.r) * s, a.g + (a.tg - a.g) * s, a.b + (a.tb - a.b) * s
    hb:SetStatusBarColor(a.r, a.g, a.b)
  end
  if uf.aggro:IsShown() and uf.threatFlash then
    uf.aggro:SetAlpha(0.35 + 0.45 * math.abs(math.sin(GetTime() * 6)))
  end
end
