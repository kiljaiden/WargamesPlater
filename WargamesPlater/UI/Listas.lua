--[[ Wargames Plater - UI/Listas.lua
     Páginas de listas: Colores de lanzamientos (color, nombre nuevo, sonido, importante), Colores de PNJ (color,
     nombre nuevo, escala, solo nombre), Listas de auras (seguidas, prohibidas, especiales, colores, fantasma),
     Animaciones por hechizo y Perfiles (crear, copiar, borrar, importar y exportar). ]]
local _, ns = ...
local WP = ns.WP
local UI = WP.UI
local C = UI.C
local D = WP.Data
local U = WP.Util
local O = WP.Options

-------------------------------------------------------------------------------
-- Lista con buscador a la izquierda y editor a la derecha
-------------------------------------------------------------------------------
local function Split(page, title, onBuildEditor)
  local left = UI.Card(page, title)
  left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(320)
  page.search = UI.Edit(left, 200, 24, "Buscar..."); page.search:SetPoint("TOPLEFT", 14, -42)
  page.add = UI.Button(left, "Añadir", 76, 24, "primary"); page.add:SetPoint("LEFT", page.search, "RIGHT", 6, 0)
  page.list = UI.List(left, 30, function(r)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.t = UI.Text(r, 11, C.text); r.t:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", -24, 0)
    r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetTexture(WP.MEDIA .. "Circle"); r.dot:SetSize(10, 10); r.dot:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnClick", function(self) page.sel = self.data.key; page:Fill() end)
  end, function(r, d)
    r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark"); r.t:SetText(d.label)
    if d.color then r.dot:SetVertexColor(d.color[1], d.color[2], d.color[3]); r.dot:Show() elseif d.set then r.dot:SetVertexColor(1, 1, 1); r.dot:Show() else r.dot:Hide() end
    r:SetSelected(d.key == page.sel)
  end)
  page.list:SetPoint("TOPLEFT", 14, -74); page.list:SetPoint("BOTTOMRIGHT", -18, 14)
  page.search.onChange = function() page:Fill() end
  local ed = UI.Card(page)
  ed:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0); ed:SetPoint("BOTTOMRIGHT")
  page.ed = ed
  ed.title = UI.Text(ed, 15, C.text); ed.title:SetPoint("TOPLEFT", 16, -16); ed.title:SetPoint("RIGHT", -16, 0)
  ed.sub = UI.Text(ed, 10, C.dim); ed.sub:SetPoint("TOPLEFT", ed.title, "BOTTOMLEFT", 0, -4)
  onBuildEditor(ed)
end

-------------------------------------------------------------------------------
-- Colores de lanzamientos
-------------------------------------------------------------------------------
O:Page({ key = "castcolors", name = "Colores de lanzamientos", group = "listas", icon = "Interface\\Icons\\Spell_Fire_FlameBolt",
  desc = "Por hechizo: color de la barra, nombre nuevo, sonido al empezar y «importante». Los hechizos vistos aparecen solos.", tags = "hechizo sonido audio",
  build = function(page)
    Split(page, "Hechizos", function(ed)
      local function rule(create)
        local r = WP.db.castColors[page.sel]
        if not r and create then r = { enabled = true }; WP.db.castColors[page.sel] = r end
        return r
      end
      ed.en = UI.Toggle(ed, "Usar estos ajustes", nil, function() local r = rule(); return r and r.enabled ~= false or false end, function(v) rule(true).enabled = v; page:Fill() end)
      ed.en:SetPoint("TOPLEFT", 16, -70); ed.en:SetPoint("RIGHT", -16, 0)
      ed.colT = UI.Text(ed, 12, C.text); ed.colT:SetPoint("TOPLEFT", 62, -114); ed.colT:SetText("Color de la barra")
      ed.col = O.ColorSwatch(ed, function() local r = rule(); return r and r.color or { 0.4, 0.4, 0.4 } end, function() page:Fill(); WP:RefreshAll() end,
        function() local r = rule(true); r.color = r.color or { 1, 0.3, 0.85 }; return r.color end)
      ed.col:SetPoint("TOPLEFT", 16, -110)
      ed.nocol = UI.Button(ed, "Sin color propio", 130, 22, "ghost", function() local r = rule(); if r then r.color = nil end; page:Fill() end); ed.nocol:SetPoint("LEFT", ed.colT, "RIGHT", 16, 0)
      ed.imp = UI.Toggle(ed, "Importante", "Color «importante» y pulso de la barra.", function() local r = rule(); return r and r.important or false end, function(v) rule(true).important = v; page:Fill() end)
      ed.imp:SetPoint("TOPLEFT", 16, -146); ed.imp:SetPoint("RIGHT", -16, 0)
      ed.ren = UI.Field(ed, "Nombre nuevo (vacío = el del juego)", 280); ed.ren:SetPoint("TOPLEFT", 16, -210)
      ed.ren.onCommit = function(e) rule(true).rename = e:GetText(); page:Fill() end
      local sounds = { { "", "Sin sonido" } }
      for _, s in ipairs(D.SOUNDS) do sounds[#sounds + 1] = s end
      local l = UI.Label(ed, "Sonido al empezar"); l:SetPoint("TOPLEFT", 16, -250)
      ed.snd = UI.Choice(ed, 220, sounds, function() local r = rule(); return r and r.audio or "" end, function(v) rule(true).audio = v; if v ~= "" then PlaySoundFile(v) end end)
      ed.snd:SetPoint("TOPLEFT", 16, -266)
      ed.del = UI.Button(ed, "Quitar sus ajustes", 150, 26, "danger", function() WP.db.castColors[page.sel] = nil; page:Fill() end); ed.del:SetPoint("BOTTOMLEFT", 16, 16)
    end)
    page.add:SetScript("OnClick", function() UI.Prompt("Nombre exacto del hechizo (o su ID):", "", function(t)
      local n = tonumber(t) and GetSpellInfo(tonumber(t)) or t
      if n and n ~= "" then WP.db.castColors[n] = WP.db.castColors[n] or { enabled = true }; page.sel = n; page:Fill() end
    end) end)
    function page:Fill()
      local q = (self.search:GetText() or ""):lower()
      local keys = {}
      for n in pairs(WP.global.spellCache) do keys[n] = true end
      for n in pairs(WP.db.castColors) do keys[n] = true end
      local rows = {}
      for n in pairs(keys) do
        if q == "" or n:lower():find(q, 1, true) then
          local sc, r = WP.global.spellCache[n], WP.db.castColors[n]
          rows[#rows + 1] = { key = n, label = n .. (sc and sc.npc and ("  |cff9e9ea8" .. sc.npc .. "|r") or ""), icon = sc and sc.icon or select(3, GetSpellInfo(n)), color = r and r.color, set = r ~= nil }
        end
      end
      table.sort(rows, function(a, b) if a.set ~= b.set then return a.set end return a.key < b.key end)
      self.list:SetData(rows)
      self.list:SetEmpty("Todavía no has visto lanzamientos.\nLos que veas en las placas aparecen aquí solos.")
      local ed = self.ed
      UI.Shown(ed, self.sel ~= nil)
      if not self.sel then return end
      local sc = WP.global.spellCache[self.sel]
      ed.title:SetText(self.sel); ed.sub:SetText(sc and (("Visto en %s · %s"):format(sc.npc or "?", sc.zone or "?")) or "")
      ed.en:Refresh(); ed.imp:Refresh(); ed.col:Refresh(); ed.snd:Refresh()
      local r = WP.db.castColors[self.sel]
      ed.ren:SetText(r and r.rename or "")
    end
  end,
  show = function(page) page:Fill() end })

-------------------------------------------------------------------------------
-- Colores de PNJ
-------------------------------------------------------------------------------
O:Page({ key = "npccolors", name = "Colores de PNJ", group = "listas", icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
  desc = "Por PNJ: color, nombre nuevo, tamaño y «solo nombre». Los PNJ vistos aparecen solos.", tags = "pnj npc nombre escala",
  build = function(page)
    Split(page, "PNJ", function(ed)
      local function rule(create)
        local r = WP.db.npcColors[page.sel]
        if not r and create then r = { enabled = true }; WP.db.npcColors[page.sel] = r end
        return r
      end
      local function upd() page:Fill(); WP:RefreshAll() end
      ed.en = UI.Toggle(ed, "Usar estos ajustes", nil, function() local r = rule(); return r and r.enabled ~= false or false end, function(v) rule(true).enabled = v; upd() end)
      ed.en:SetPoint("TOPLEFT", 16, -70); ed.en:SetPoint("RIGHT", -16, 0)
      ed.colT = UI.Text(ed, 12, C.text); ed.colT:SetPoint("TOPLEFT", 62, -114); ed.colT:SetText("Color de la barra")
      ed.col = O.ColorSwatch(ed, function() local r = rule(); return r and r.color or { 0.4, 0.4, 0.4 } end, upd,
        function() local r = rule(true); r.color = r.color or { 0.9, 0.4, 0.1 }; return r.color end)
      ed.col:SetPoint("TOPLEFT", 16, -110)
      ed.nocol = UI.Button(ed, "Sin color propio", 130, 22, "ghost", function() local r = rule(); if r then r.color = nil end; upd() end); ed.nocol:SetPoint("LEFT", ed.colT, "RIGHT", 16, 0)
      ed.only = UI.Toggle(ed, "Solo el nombre", "Sin barra de vida.", function() local r = rule(); return r and r.onlyName or false end, function(v) rule(true).onlyName = v; upd() end)
      ed.only:SetPoint("TOPLEFT", 16, -146); ed.only:SetPoint("RIGHT", -16, 0)
      ed.ren = UI.Field(ed, "Nombre nuevo (vacío = el del juego)", 280); ed.ren:SetPoint("TOPLEFT", 16, -210)
      ed.ren.onCommit = function(e) rule(true).rename = e:GetText(); upd() end
      local l = UI.Label(ed, "Tamaño"); l:SetPoint("TOPLEFT", 16, -250)
      ed.sc = UI.Slider(ed, 200, 0.5, 2, 0.05, 1, function(v) rule(true).scale = v; upd() end, function(v) return ("%d%%"):format(v * 100 + 0.5) end)
      ed.sc:SetPoint("TOPLEFT", 16, -268)
      ed.del = UI.Button(ed, "Quitar sus ajustes", 150, 26, "danger", function() WP.db.npcColors[page.sel] = nil; upd() end); ed.del:SetPoint("BOTTOMLEFT", 16, 16)
    end)
    page.add:SetScript("OnClick", function() UI.Prompt("Nombre exacto del PNJ (o su ID; con tu objetivo puesto se rellena solo):", UnitExists("target") and not UnitIsPlayer("target") and UnitName("target") or "", function(t)
      if t == "" then return end
      local key = tonumber(t) or t
      WP.db.npcColors[key] = WP.db.npcColors[key] or { enabled = true }; page.sel = key; page:Fill()
    end) end)
    function page:Fill()
      local q = (self.search:GetText() or ""):lower()
      local keys = {}
      for k in pairs(WP.global.npcCache) do keys[k] = true end
      for k in pairs(WP.db.npcColors) do keys[k] = true end
      local rows = {}
      for k in pairs(keys) do
        local nc = WP.global.npcCache[k]
        local name = nc and nc.name or tostring(k)
        if q == "" or name:lower():find(q, 1, true) or tostring(k):find(q, 1, true) then
          local r = WP.db.npcColors[k]
          rows[#rows + 1] = { key = k, label = name .. (nc and nc.zone ~= "" and ("  |cff9e9ea8" .. nc.zone .. "|r") or ""), icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", color = r and r.color, set = r ~= nil }
        end
      end
      table.sort(rows, function(a, b) if a.set ~= b.set then return a.set end return a.label < b.label end)
      self.list:SetData(rows)
      self.list:SetEmpty("Todavía no has visto PNJ.\nLos que veas aparecen aquí solos.")
      local ed = self.ed
      UI.Shown(ed, self.sel ~= nil)
      if not self.sel then return end
      local nc = WP.global.npcCache[self.sel]
      ed.title:SetText(nc and nc.name or tostring(self.sel)); ed.sub:SetText((type(self.sel) == "number" and ("ID " .. self.sel) or "por nombre") .. (nc and ("  ·  " .. nc.zone) or ""))
      ed.en:Refresh(); ed.only:Refresh(); ed.col:Refresh()
      local r = WP.db.npcColors[self.sel]
      ed.ren:SetText(r and r.rename or "")
      ed.sc.quiet = true; ed.sc:SetValue(r and r.scale or 1); ed.sc.quiet = nil
    end
  end,
  show = function(page) page:Fill() end })

-------------------------------------------------------------------------------
-- Listas de auras
-------------------------------------------------------------------------------
local AURA_LISTS = {
  { "tracked.debuffs", "Debilitaciones seguidas", "Se ven siempre (también en modo manual)." },
  { "tracked.buffs", "Beneficios seguidos", "Se ven siempre." },
  { "banned.debuffs", "Debilitaciones prohibidas", "No se ven nunca." },
  { "banned.buffs", "Beneficios prohibidos", "No se ven nunca." },
  { "special.list", "Fila especial", "Van a la fila de la derecha, más grandes." },
  { "colors", "Colores por aura", "Pintan la barra de la unidad que la tiene." },
}
O:Page({ key = "auralists", name = "Listas de auras", group = "listas", icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
  desc = "Auras seguidas, prohibidas, de la fila especial, colores por aura y auras fantasma.", tags = "aura buff debuff fantasma",
  build = function(page)
    page.which = 1
    local top = UI.Card(page); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(48)
    page.tabs = {}
    local prev
    for i, l in ipairs(AURA_LISTS) do
      local b = UI.Button(top, l[2], 100, 26, "ghost", function() page.which = i; page:Fill() end)
      UI.Fit(b, 20, 80)
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", 12, 0) end
      page.tabs[i] = b; prev = b
    end
    local gb = UI.Button(top, "Fantasma", 100, 26, "ghost", function() page.which = 0; page:Fill() end); UI.Fit(gb, 20, 80); gb:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    page.tabs[0] = gb
    local card = UI.Card(page); card:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12); card:SetPoint("BOTTOMRIGHT")
    page.help = UI.Text(card, 10, C.dim); page.help:SetPoint("TOPLEFT", 16, -14); page.help:SetPoint("RIGHT", -200, 0)
    page.addB = UI.Button(card, "Añadir aura", 120, 26, "primary"); page.addB:SetPoint("TOPRIGHT", -16, -10)
    page.ghostOpts = CreateFrame("Frame", nil, card); page.ghostOpts:SetPoint("TOPLEFT", 16, -40); page.ghostOpts:SetPoint("RIGHT", -16, 0); page.ghostOpts:SetHeight(34)
    local gt = UI.Toggle(page.ghostOpts, "Auras fantasma activadas", "Tus auras que faltan sobre el enemigo se ven en gris (en combate).", function() return WP.db.auras.ghost.enabled end, function(v) WP.db.auras.ghost.enabled = v end)
    gt:SetPoint("TOPLEFT"); gt:SetPoint("RIGHT")
    page.gt = gt
    page.list = UI.List(card, 30, function(r)
      r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      r.t = UI.Text(r, 11, C.text); r.t:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.t:SetWidth(260)
      r.sw = O.ColorSwatch(r, function() return r.data and r.data.color end, function() WP:RefreshAll() end); r.sw:SetPoint("LEFT", r.t, "RIGHT", 8, 0)
      r.mine = UI.Toggle(r, "Solo las mías", nil, function() return r.data and r.data.mine or false end, function(v) if r.data then r.data.setMine(v) end end)
      r.mine:SetPoint("LEFT", r.sw, "RIGHT", 14, 0); r.mine:SetWidth(170)
      r.x = UI.Button(r, "x", 22, 20, "flat", function() if r.data then r.data.remove(); page:Fill() end end); r.x:SetPoint("RIGHT", -6, 0)
    end, function(r, d)
      r.icon:SetTexture(d.icon); r.t:SetText(d.label)
      UI.Shown(r.sw, d.color ~= nil); if d.color then r.sw:Refresh() end
      UI.Shown(r.mine, d.setMine ~= nil); r.mine:Refresh()
    end)
    page.list:SetPoint("TOPLEFT", 16, -80); page.list:SetPoint("BOTTOMRIGHT", -20, 14)
    page.addB:SetScript("OnClick", function()
      UI.Prompt("Nombre exacto del aura (o su ID):", "", function(t)
        local name = tonumber(t) and GetSpellInfo(tonumber(t)) or t
        if not name or name == "" then return end
        local db = WP.db.auras
        if page.which == 0 then
          db.ghost.list[WP.class] = db.ghost.list[WP.class] or {}
          table.insert(db.ghost.list[WP.class], name)
        else
          local path = AURA_LISTS[page.which][1]
          local t2 = O.Get("auras." .. path)
          if path == "colors" then t2[name] = { color = { 1, 0.5, 0.1 }, onlyMine = false } else t2[name] = true end
        end
        page:Fill(); WP:RefreshAll()
      end)
    end)
    function page:Fill()
      for i, b in pairs(self.tabs) do b:SetActive(i == self.which) end
      local db = WP.db.auras
      local rows = {}
      UI.Shown(self.ghostOpts, self.which == 0)
      if self.which == 0 then
        self.gt:Refresh()
        self.help:SetText("Auras fantasma de tu clase (" .. (LOCALIZED_CLASS_NAMES_MALE[WP.class] or WP.class) .. "): las que debes mantener sobre el enemigo.")
        local list = db.ghost.list[WP.class] or {}
        for i, n in ipairs(list) do rows[#rows + 1] = { label = n, icon = select(3, GetSpellInfo(n)) or "Interface\\Icons\\INV_Misc_QuestionMark", remove = function() table.remove(list, i) end } end
        self.list:SetPoint("TOPLEFT", 16, -80)
      else
        local def = AURA_LISTS[self.which]
        self.help:SetText(def[3])
        local t = O.Get("auras." .. def[1])
        for n, v in pairs(t) do
          local e = { label = tostring(n), icon = select(3, GetSpellInfo(n)) or "Interface\\Icons\\INV_Misc_QuestionMark", remove = function() t[n] = nil end }
          if def[1] == "colors" then e.color = v.color; e.mine = v.onlyMine; e.setMine = function(x) v.onlyMine = x end end
          if def[1] == "special.list" then e.mine = db.special.mine[n]; e.setMine = function(x) db.special.mine[n] = x or nil end end
          rows[#rows + 1] = e
        end
        self.list:SetPoint("TOPLEFT", 16, -44)
        table.sort(rows, function(a, b) return a.label < b.label end)
      end
      self.list:SetData(rows)
      self.list:SetEmpty("Lista vacía. Pulsa «Añadir aura».")
    end
  end,
  show = function(page) page:Fill() end })

-------------------------------------------------------------------------------
-- Animaciones
-------------------------------------------------------------------------------
local KINDS = { { "sacudida", "Sacudida" }, { "escala", "Crecer" }, { "destello", "Destello" } }
O:Page({ key = "animaciones", name = "Animaciones", group = "listas", icon = "Interface\\Icons\\Spell_Nature_Lightning",
  desc = "Cuando golpeas con estos hechizos, la placa del objetivo se sacude, crece o destella.", tags = "efecto golpe crítico",
  build = function(page)
    Split(page, "Hechizos", function(ed)
      ed.en = UI.Toggle(ed, "Activada", nil, function() local a = WP.db.animations[page.sel]; return a and a.enabled ~= false or false end,
        function(v) local a = WP.db.animations[page.sel]; if a then a.enabled = v end end)
      ed.en:SetPoint("TOPLEFT", 16, -70); ed.en:SetPoint("RIGHT", -16, 0)
      ed.addE = UI.Button(ed, "Añadir efecto", 130, 24, "ghost", function()
        local a = WP.db.animations[page.sel]; if not a then return end
        table.insert(a.effects, { kind = "sacudida", duration = 0.2, amount = 1 }); page:Fill()
      end)
      ed.addE:SetPoint("TOPLEFT", 16, -110)
      ed.test = UI.Button(ed, "Probar en mi objetivo", 170, 24, "ghost", function()
        local uf = WP:PlateForUnit("target"); local a = WP.db.animations[page.sel]
        if uf and a then WP:Fire("ANIM_TEST", uf, a) end
      end)
      ed.test:SetPoint("LEFT", ed.addE, "RIGHT", 6, 0)
      ed.rows = {}
      ed.del = UI.Button(ed, "Borrar animación", 150, 26, "danger", function() WP.db.animations[page.sel] = nil; page.sel = nil; page:Fill() end); ed.del:SetPoint("BOTTOMLEFT", 16, 16)
    end)
    page.add:SetScript("OnClick", function() UI.Prompt("Nombre exacto del hechizo (o ID). «Ataque cuerpo a cuerpo» para los golpes normales:", "", function(t)
      local n = tonumber(t) and GetSpellInfo(tonumber(t)) or t
      if n and n ~= "" then WP.db.animations[n] = WP.db.animations[n] or { enabled = true, effects = { { kind = "sacudida", duration = 0.2, amount = 1 } } }; page.sel = n; page:Fill() end
    end) end)
    function page:Fill()
      local rows = {}
      local q = (self.search:GetText() or ""):lower()
      for n, a in pairs(WP.db.animations) do
        if q == "" or n:lower():find(q, 1, true) then rows[#rows + 1] = { key = n, label = n, icon = select(3, GetSpellInfo(n)), set = a.enabled ~= false } end
      end
      table.sort(rows, function(a, b) return a.key < b.key end)
      self.list:SetData(rows); self.list:SetEmpty("Sin animaciones. Pulsa «Añadir».")
      local ed = self.ed
      local a = self.sel and WP.db.animations[self.sel]
      UI.Shown(ed, a ~= nil)
      if not a then return end
      ed.title:SetText(self.sel); ed.sub:SetText(#a.effects .. " efectos"); ed.en:Refresh()
      for i, e in ipairs(a.effects) do
        local r = ed.rows[i]
        if not r then
          r = CreateFrame("Frame", nil, ed); r:SetHeight(44)
          r.kind = UI.Choice(r, 130, KINDS, function() return r.e.kind end, function(v) r.e.kind = v end); r.kind:SetPoint("LEFT", 0, 0)
          r.dur = UI.Slider(r, 110, 0.1, 1, 0.05, 0.2, function(v) r.e.duration = v end, function(v) return ("%.2f s"):format(v) end); r.dur:SetPoint("LEFT", r.kind, "RIGHT", 14, 0)
          r.amt = UI.Slider(r, 100, 0.2, 3, 0.1, 1, function(v) r.e.amount = v end, function(v) return ("x%.1f"):format(v) end); r.amt:SetPoint("LEFT", r.dur, "RIGHT", 60, 0)
          r.crit = UI.Switch(r, false, function(on) r.e.critOnly = on end); r.crit:SetPoint("LEFT", r.amt, "RIGHT", 54, 0)
          r.critT = UI.Text(r, 10, C.dim); r.critT:SetPoint("LEFT", r.crit, "RIGHT", 4, 0); r.critT:SetText("solo críticos")
          r.x = UI.Button(r, "x", 22, 20, "flat", function() table.remove(a.effects, r.i); page:Fill() end); r.x:SetPoint("RIGHT", -6, 0)
          ed.rows[i] = r
        end
        r.e, r.i = e, i
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 16, -150 - (i - 1) * 48); r:SetPoint("RIGHT", -16, 0)
        r.kind:Refresh(); r.dur.quiet = true; r.dur:SetValue(e.duration or 0.2); r.dur.quiet = nil
        r.amt.quiet = true; r.amt:SetValue(e.amount or 1); r.amt.quiet = nil; r.crit:SetChecked(e.critOnly)
        r:Show()
      end
      for i = #a.effects + 1, #ed.rows do ed.rows[i]:Hide() end
    end
  end,
  show = function(page) page:Fill() end })

-------------------------------------------------------------------------------
-- Perfiles
-------------------------------------------------------------------------------
O:Page({ key = "perfiles", name = "Perfiles", group = "avanzado", icon = "Interface\\Icons\\INV_Misc_Note_05",
  desc = "Un perfil por personaje o compartido; copiar, borrar, importar y exportar como texto.", tags = "importar exportar perfil",
  build = function(page)
    local card = UI.Card(page, "Perfiles", "Interface\\Icons\\INV_Misc_Note_05"); card:SetAllPoints()
    local bs = UI.ButtonRow(card, {
      { "Nuevo", "primary", function() UI.Prompt("Nombre del perfil nuevo:", "", function(t) if t ~= "" then WP:LoadProfile(t); page:Fill() end end) end },
      { "Copiar el actual", "ghost", function() UI.Prompt("Nombre de la copia:", WP.profileName .. " 2", function(t)
        if t ~= "" then WargamesPlaterDB.profiles[t] = WP.Copy(WP.db); WP:LoadProfile(t); page:Fill() end end) end },
      { "Exportar", "ghost", function() UI.CopyBox("Perfil «" .. WP.profileName .. "»", U.Export("perfil", WP.db)) end },
      { "Importar", "ghost", function() UI.CopyBox("Pega un perfil, un script o un mod de Wargames Plater", "", function(t)
        local kind, data = U.Import(t)
        if not kind then WP:Print(data or "texto no válido") return end
        if kind == "perfil" then UI.Prompt("Nombre para el perfil importado:", "Importado", function(n) if n ~= "" then WargamesPlaterDB.profiles[n] = data; WP:LoadProfile(n); page:Fill() end end)
        else WP.Scripts:Add(kind, data) end
      end, "Importar") end },
      { "Volver a los valores de fábrica", "danger", function() UI.Confirm("¿Borrar todos los ajustes del perfil «" .. WP.profileName .. "»?", function()
        WargamesPlaterDB.profiles[WP.profileName] = nil; WP:LoadProfile(WP.profileName); page:Fill() end) end },
    }, 26)
    bs[1]:SetPoint("TOPLEFT", 16, -44)
    page.list = UI.List(card, 36, function(r)
      r.n = UI.Text(r, 13, C.text); r.n:SetPoint("LEFT", 12, 0)
      r.who = UI.Text(r, 10, C.dim); r.who:SetPoint("LEFT", r.n, "RIGHT", 10, 0); r.who:SetPoint("RIGHT", -200, 0)
      r.use = UI.Button(r, "Usar", 70, 24, "primary", function() WP:LoadProfile(r.data); page:Fill() end); r.use:SetPoint("RIGHT", -86, 0)
      r.del = UI.Button(r, "Borrar", 70, 24, "danger", function()
        if r.data == WP.profileName then WP:Print("no se puede borrar el perfil en uso.") return end
        UI.Confirm("¿Borrar el perfil «" .. r.data .. "»?", function() WargamesPlaterDB.profiles[r.data] = nil; page:Fill() end)
      end)
      r.del:SetPoint("RIGHT", -8, 0)
    end, function(r, name)
      r.n:SetText(name .. (name == WP.profileName and "  |cff66e07a(en uso)|r" or ""))
      local who = {}
      for ch, p in pairs(WargamesPlaterDB.chars) do if p == name then who[#who + 1] = ch end end
      r.who:SetText(table.concat(who, ", "))
      UI.Enabled(r.use, name ~= WP.profileName)
    end)
    page.list:SetPoint("TOPLEFT", 16, -84); page.list:SetPoint("BOTTOMRIGHT", -20, 14)
    function page:Fill()
      local names = {}
      for n in pairs(WargamesPlaterDB.profiles) do names[#names + 1] = n end
      table.sort(names)
      self.list:SetData(names)
    end
  end,
  show = function(page) page:Fill() end })
