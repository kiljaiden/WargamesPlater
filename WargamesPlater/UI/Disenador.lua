--[[ Wargames Plater - UI/Disenador.lua
     Diseñador visual: una placa de muestra (con barra de lanzamiento en marcha) del tipo que elijas. Haz clic en un
     elemento de la muestra o de la lista y muévelo, cambia su tamaño y su color; todo se ve al momento en la muestra
     y en las placas de verdad. ]]
local _, ns = ...
local WP = ns.WP
local UI = WP.UI
local C = UI.C
local D = WP.Data
local O = WP.Options

local ELEMENTS = {
  { key = "name", label = "Nombre", fs = "nameText" },
  { key = "health", label = "Vida (texto)", fs = "hpText" },
  { key = "level", label = "Nivel", fs = "levelText" },
  { key = "spellName", label = "Nombre del hechizo", cast = "name" },
  { key = "castTime", label = "Tiempo del lanzamiento", cast = "time" },
  { key = "castTarget", label = "Objetivo del lanzamiento", cast = "target" },
}

O:Page({ key = "disenador", name = "Diseñador", group = "placas", icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
  desc = "Coloca y ajusta cada elemento sobre una placa de muestra.", tags = "diseño posición anclaje",
  build = function(page)
    page.kind = "enemynpc"
    page.el = 1
    -- escenario
    local stage = UI.Card(page, "Muestra", "Interface\\Icons\\INV_Misc_Spyglass_03")
    stage:SetPoint("TOPLEFT"); stage:SetPoint("TOPRIGHT"); stage:SetHeight(230)
    stage.bg = stage:CreateTexture(nil, "BORDER"); stage.bg:SetPoint("TOPLEFT", 1, -40); stage.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    stage.bg:SetTexture("Interface\\Glues\\LoadingScreens\\LoadScreenNorthrendWide"); stage.bg:SetAlpha(0.35); stage.bg:SetTexCoord(0.2, 0.8, 0.3, 0.7)
    local kc = UI.Choice(stage, 220, D.KINDS, function() return page.kind end, function(v) page.kind = v; page:Fill() end)
    kc:SetPoint("TOPRIGHT", -14, -8)
    -- placa falsa
    local fakePlate = CreateFrame("Frame", nil, stage)
    fakePlate:SetSize(150, 30); fakePlate:SetPoint("CENTER", stage, "CENTER", 0, -10)
    local uf = CreateFrame("Frame", nil, fakePlate)
    uf.plate = fakePlate
    uf.b = {}
    WP.Plate:Build(uf)
    WP:Fire("CREATED", uf)
    page.uf = uf
    -- zonas de clic sobre los textos
    page.hot = {}
    for i, e in ipairs(ELEMENTS) do
      local h = CreateFrame("Button", nil, uf); h:SetFrameLevel(uf:GetFrameLevel() + 30)
      h.hl = h:CreateTexture(nil, "OVERLAY"); h.hl:SetAllPoints(); h.hl:SetTexture("Interface\\Buttons\\WHITE8X8"); h.hl:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.25); h.hl:Hide()
      h:SetScript("OnEnter", function(self) self.hl:Show(); GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(e.label); GameTooltip:Show() end)
      h:SetScript("OnLeave", function(self) if page.el ~= i then self.hl:Hide() end; GameTooltip:Hide() end)
      h:SetScript("OnClick", function() page.el = i; page:Fill() end)
      page.hot[i] = h
    end
    -- lista de elementos y editor
    local left = UI.Card(page, "Elementos")
    left:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -14); left:SetPoint("BOTTOMLEFT"); left:SetWidth(240)
    page.list = UI.List(left, 28, function(r)
      r.t = UI.Text(r, 12, C.text); r.t:SetPoint("LEFT", 10, 0)
      r:SetScript("OnClick", function(self) page.el = self.index; page:Fill() end)
    end, function(r, e, i) r.t:SetText(e.label); r:SetSelected(i == page.el) end)
    page.list:SetPoint("TOPLEFT", 14, -44); page.list:SetPoint("BOTTOMRIGHT", -18, 14)
    local ed = UI.Card(page); ed:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0); ed:SetPoint("BOTTOMRIGHT")
    page.ed = ed
    ed.title = UI.Text(ed, 14, C.text); ed.title:SetPoint("TOPLEFT", 16, -14)
    local function path(sub) return page.kind .. "." .. ELEMENTS[page.el].key .. "." .. sub end
    local function apply() page:Fill(); WP:RefreshAll() end
    ed.show = UI.Toggle(ed, "Mostrar", nil, function() return O.Get(path("show")) end, function(v) O.Set(path("show"), v); apply() end)
    ed.show:SetPoint("TOPLEFT", 16, -40); ed.show:SetWidth(220)
    local l1 = UI.Label(ed, "Posición"); l1:SetPoint("TOPLEFT", 16, -76)
    ed.side = UI.Choice(ed, 220, D.SIDES, function() return O.Get(path("anchor.1")) end, function(v) O.Set(path("anchor.1"), v); apply() end)
    ed.side:SetPoint("TOPLEFT", 16, -92)
    local l2 = UI.Label(ed, "A los lados"); l2:SetPoint("TOPLEFT", 16, -126)
    ed.x = UI.Slider(ed, 200, -60, 60, 1, 0, function(v) O.Set(path("anchor.2"), v); apply() end); ed.x:SetPoint("TOPLEFT", 16, -144)
    local l3 = UI.Label(ed, "Arriba o abajo"); l3:SetPoint("TOPLEFT", 16, -170)
    ed.y = UI.Slider(ed, 200, -40, 40, 1, 0, function(v) O.Set(path("anchor.3"), v); apply() end); ed.y:SetPoint("TOPLEFT", 16, -188)
    local l4 = UI.Label(ed, "Tamaño"); l4:SetPoint("TOPLEFT", 300, -76)
    ed.size = UI.Slider(ed, 200, 6, 24, 1, 10, function(v) O.Set(path("size"), v); apply() end); ed.size:SetPoint("TOPLEFT", 300, -94)
    ed.colT = UI.Text(ed, 12, C.text); ed.colT:SetPoint("TOPLEFT", 346, -130); ed.colT:SetText("Color")
    ed.col = O.ColorSwatch(ed, function() return O.Get(path("color")) end, apply); ed.col:SetPoint("TOPLEFT", 300, -126)
    local l5 = UI.Label(ed, "Ancho de la placa"); l5:SetPoint("TOPLEFT", 300, -170)
    ed.w = UI.Slider(ed, 200, 40, 300, 1, 130, function(v) O.Set(page.kind .. ".width", v); apply() end); ed.w:SetPoint("TOPLEFT", 300, -188)
    local l6 = UI.Label(ed, "Alto de la placa"); l6:SetPoint("TOPLEFT", 300, -214)
    ed.h = UI.Slider(ed, 200, 2, 40, 1, 12, function(v) O.Set(page.kind .. ".height", v); apply() end); ed.h:SetPoint("TOPLEFT", 300, -232)
    local l7 = UI.Label(ed, "Alto de la barra de lanzamiento"); l7:SetPoint("TOPLEFT", 16, -214)
    ed.ch = UI.Slider(ed, 200, 4, 30, 1, 11, function(v) O.Set(page.kind .. ".castHeight", v); apply() end); ed.ch:SetPoint("TOPLEFT", 16, -232)

    function page:Fill()
      local uf = self.uf
      local k = page.kind
      uf.kind = k
      uf.name = (k:find("player") and "Arequipa") or "Señor de la guerra"
      uf.level, uf.hp, uf.hpMax = 80, 70, 100
      uf.reaction = k:find("friendly") and "friendly" or "hostile"
      uf.isPlayer = k:find("player") and true or false
      uf.class = uf.isPlayer and "PALADIN" or nil
      uf.classification = uf.isPlayer and "normal" or "elite"
      uf.raidIcon = 8
      uf.isTarget = true
      WP.active[uf] = nil
      WP.Plate:Apply(uf)
      WP.Plate:Update(uf, true)
      uf:SetAlpha(1)
      uf.castInfo = uf.castInfo or { name = "Bola de fuego", icon = select(3, GetSpellInfo(133)), start = GetTime(), finish = GetTime() + 3, channel = false, source = "blizzard" }
      uf.cast:Show(); uf.cast:SetAlpha(1); uf.castEnd = nil
      uf.cast.name:SetText(uf.castInfo.name); uf.cast.icon:SetTexture(uf.castInfo.icon); uf.cast.icon:Show(); uf.cast.iconEdge:Show()
      if WP.db[k].castTarget.show then uf.cast.target:SetText("Don Arequipa") end
      -- zonas de clic
      for i, e in ipairs(ELEMENTS) do
        local fs = e.fs and uf[e.fs] or (e.cast and uf.cast[e.cast])
        local h = self.hot[i]
        h:ClearAllPoints()
        if fs and fs:IsShown() and (fs:GetText() or "") ~= "" then
          h:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 2); h:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2); h:Show()
        else h:Hide() end
        UI.Shown(h.hl, i == self.el)
      end
      self.list:SetData(ELEMENTS)
      local kname = k
      for _, x in ipairs(D.KINDS) do if x[1] == k then kname = x[2] end end
      ed.title:SetText(ELEMENTS[self.el].label .. "  |cff9e9ea8(" .. kname .. ")|r")
      ed.show:Refresh(); ed.side:Refresh(); ed.col:Refresh()
      local function setS(s, v) s.quiet = true; s:SetValue(v or 0); s.quiet = nil end
      setS(ed.x, O.Get(path("anchor.2"))); setS(ed.y, O.Get(path("anchor.3"))); setS(ed.size, O.Get(path("size")))
      setS(ed.w, WP.db[k].width); setS(ed.h, WP.db[k].height); setS(ed.ch, WP.db[k].castHeight)
    end
    -- la muestra de lanzamiento se repite
    page.OnTick = function(p)
      local i = p.uf.castInfo
      if i and GetTime() > i.finish then i.start, i.finish = GetTime(), GetTime() + 3 end
    end
  end,
  show = function(page) page:Fill() end })
