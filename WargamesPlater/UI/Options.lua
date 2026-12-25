--[[ Wargames Plater - UI/Options.lua
     Ventana de opciones: cabecera con el logo de la Comunidad Wargames, barra lateral por secciones con buscador,
     página a la derecha y pie. Incluye un constructor de formularios: cada página se describe como una lista de
     controles con una ruta dentro del perfil («enemynpc.name.size») y al cambiar algo se redibujan las placas. ]]
local _, ns = ...
local WP = ns.WP
local UI = WP.UI
local C = UI.C
local M = WP.MEDIA

-- (1.0.5) letra y escala de esta ventana (UI/Letra.lua, botón «Aa»): WargamesPlaterDB.letra
local LT = ns.Letra
LT:Init(function()
  local db = WargamesPlaterDB
  if type(db) ~= "table" then return nil end
  db.letra = db.letra or {}
  return db.letra
end)
LT:Add("WargamesPlaterOptions", { escala = true })
LT:Add("WargamesPLMenu"); LT:Add("WargamesPLDialog")

local O = { pages = {}, defs = {} }
WP.Options = O
local f
local RAIL, HEAD = 230, 78

-------------------------------------------------------------------------------
-- Rutas dentro del perfil
-------------------------------------------------------------------------------
local function getPath(path)
  local t = WP.db
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[tonumber(part) or part]
  end
  return t
end
local function setPath(path, v)
  local t = WP.db
  local parts = {}
  for part in path:gmatch("[^%.]+") do parts[#parts + 1] = tonumber(part) or part end
  for i = 1, #parts - 1 do t[parts[i]] = t[parts[i]] or {}; t = t[parts[i]] end
  t[parts[#parts]] = v
end
O.Get, O.Set = getPath, setPath

local function changed(item)
  if item and item.onChange then item.onChange() end
  WP:RefreshAll()
  if WP.Personal then WP.Personal() end
end

-------------------------------------------------------------------------------
-- Selector de color (el del juego)
-------------------------------------------------------------------------------
function O.PickColor(c, onChange)
  local r, g, b, a = c[1], c[2], c[3], c[4]
  ColorPickerFrame.hasOpacity = a ~= nil
  ColorPickerFrame.opacity = 1 - (a or 1)
  ColorPickerFrame.previousValues = { r, g, b, a }
  ColorPickerFrame.func = function()
    local nr, ng, nb = ColorPickerFrame:GetColorRGB()
    c[1], c[2], c[3] = nr, ng, nb
    if a ~= nil then c[4] = 1 - OpacitySliderFrame:GetValue() end
    onChange()
  end
  ColorPickerFrame.opacityFunc = ColorPickerFrame.func
  ColorPickerFrame.cancelFunc = function(prev) c[1], c[2], c[3], c[4] = prev[1], prev[2], prev[3], prev[4]; onChange() end
  ColorPickerFrame:SetColorRGB(r, g, b)
  ShowUIPanel(ColorPickerFrame)
end

function O.ColorSwatch(parent, getC, onChange, getEdit)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(36, 18)
  b.edge = UI.Tex(b, "BACKGROUND", { 0, 0, 0 }, 1); b.edge:SetAllPoints()
  b.c = UI.Tex(b, "ARTWORK", { 1, 1, 1 }, 1); b.c:SetPoint("TOPLEFT", 2, -2); b.c:SetPoint("BOTTOMRIGHT", -2, 2)
  function b:Refresh() local c = getC(); if c then self.c:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end end
  b:SetScript("OnClick", function(self) local c = (getEdit or getC)(); if c then O.PickColor(c, function() self:Refresh(); onChange() end) end end)
  b:Refresh()
  return b
end

-------------------------------------------------------------------------------
-- Constructor de formularios
--   { "header", "Título" } · { "toggle", "Etiqueta", "ruta", "ayuda" } · { "slider", "Etiqueta", "ruta", min, max, paso, fmt }
--   { "choice", "Etiqueta", "ruta", lista } · { "color", "Etiqueta", "ruta" } · { "text", "Etiqueta", "ruta" }
--   { "button", "Etiqueta", función } · { "note", "texto" } · { "custom", alto, función(frame) }
--   y en cada uno: cond = función que dice si se muestra
-------------------------------------------------------------------------------
function O.Form(page, items, cols)
  local sf, child = UI.Scroll(page)
  sf:SetPoint("TOPLEFT", 0, 0); sf:SetPoint("BOTTOMRIGHT", -12, 0)
  page.controls = {}
  cols = cols or 2
  local colW
  local function layout()
    local w = sf:GetWidth()
    if w < 50 then w = 760 end
    colW = (w - (cols - 1) * 24) / cols
    local y = { 0, 0, 0 }
    local col = 1
    for _, ctl in ipairs(page.controls) do
      local it = ctl.item
      if not ctl:IsShown() then
        -- oculto por su condición: no ocupa sitio
      elseif it[1] == "header" then
        local top = math.max(y[1], y[2], y[3])
        for i = 1, cols do y[i] = top end
        col = 1
        ctl:ClearAllPoints(); ctl:SetPoint("TOPLEFT", 0, -top - (top > 0 and 14 or 0)); ctl:SetWidth(w)
        local h = ctl:GetHeight() + (top > 0 and 14 or 0)
        for i = 1, cols do y[i] = top + h end
      else
        ctl:ClearAllPoints(); ctl:SetPoint("TOPLEFT", (col - 1) * (colW + 24), -y[col]); ctl:SetWidth(colW)
        y[col] = y[col] + ctl:GetHeight() + 8
        col = (it.full or cols == 1) and 1 or (col % cols + 1)
        if it.full then local top = math.max(y[1], y[2], y[3]); for i = 1, cols do y[i] = top end end
      end
    end
    sf:SetContentHeight(math.max(y[1], y[2], y[3]) + 20)
  end
  for _, it in ipairs(items) do
    local kind = it[1]
    local ctl = CreateFrame("Frame", nil, child)
    ctl.item = it
    if kind == "header" then
      ctl:SetHeight(26)
      ctl.t = UI.Text(ctl, 13, C.text); ctl.t:SetPoint("BOTTOMLEFT", 0, 6); ctl.t:SetText(it[2])
      ctl.line = UI.Tex(ctl, "ARTWORK", C.accent, 0.7); ctl.line:SetHeight(1); ctl.line:SetPoint("BOTTOMLEFT"); ctl.line:SetPoint("BOTTOMRIGHT")
    elseif kind == "toggle" then
      local r = UI.Toggle(ctl, it[2], it[4], function() return getPath(it[3]) end, function(v) setPath(it[3], v); changed(it) end)
      r:SetPoint("TOPLEFT"); r:SetPoint("TOPRIGHT")
      ctl:SetHeight(r:GetHeight()); ctl.refresh = function() r:Refresh() end
    elseif kind == "slider" then
      ctl:SetHeight(40)
      local l = UI.Label(ctl, it[2]); l:SetPoint("TOPLEFT")
      local s = UI.Slider(ctl, 200, it[4], it[5], it[6] or 1, getPath(it[3]) or it[4], function(v) setPath(it[3], v); changed(it) end, it[7])
      s:SetPoint("TOPLEFT", 0, -18)
      ctl.refresh = function() s.quiet = true; s:SetValue(getPath(it[3]) or it[4]); s.quiet = nil end
    elseif kind == "choice" then
      ctl:SetHeight(44)
      local l = UI.Label(ctl, it[2]); l:SetPoint("TOPLEFT")
      local ch = UI.Choice(ctl, 220, it[4], function() return getPath(it[3]) end, function(v) setPath(it[3], v); changed(it) end)
      ch:SetPoint("TOPLEFT", 0, -16)
      ctl.refresh = function() ch:Refresh() end
    elseif kind == "color" then
      ctl:SetHeight(24)
      local t = UI.Text(ctl, 12, C.text); t:SetPoint("LEFT", 46, 0); t:SetText(it[2])
      local sw = O.ColorSwatch(ctl, function() return getPath(it[3]) end, function() changed(it) end)
      sw:SetPoint("LEFT")
      ctl.refresh = function() sw:Refresh() end
    elseif kind == "text" then
      ctl:SetHeight(44)
      local e = UI.Field(ctl, it[2], 220); e:SetPoint("TOPLEFT", 0, -16)
      e.onCommit = function(x) setPath(it[3], x:GetText() or ""); changed(it) end
      ctl.refresh = function() e:SetText(tostring(getPath(it[3]) or "")) end
    elseif kind == "button" then
      ctl:SetHeight(28)
      local b = UI.Button(ctl, it[2], 200, 26, it.style or "ghost", function() it[3](); if page.Refresh then page:Refresh() end end)
      UI.Fit(b, 30, 120); b:SetPoint("TOPLEFT")
    elseif kind == "note" then
      local t = UI.Text(ctl, 10, C.dim); t:SetPoint("TOPLEFT"); t:SetPoint("RIGHT"); t:SetText(it[2])
      ctl:SetHeight(math.max(14, (select(2, t:GetText():gsub("\n", "")) + 1) * 13 + 4))
      ctl.full = true; it.full = true
    elseif kind == "custom" then
      ctl:SetHeight(it[2]); it[3](ctl)
      it.full = it.full ~= false
    end
    page.controls[#page.controls + 1] = ctl
  end
  function page:Refresh()
    for _, ctl in ipairs(self.controls) do
      local it = ctl.item
      if ctl.refresh then ctl.refresh() end
      if it.cond then if it.cond() then ctl:Show() else ctl:Hide() end end
    end
    layout()
  end
  sf:HookScript("OnSizeChanged", function() layout() end)
  return sf
end

-------------------------------------------------------------------------------
-- Registro de páginas: O:Page({ key, name, group, icon, build = función(page), show = función(page) })
-------------------------------------------------------------------------------
O.GROUPS = { { "inicio", "Inicio" }, { "placas", "Placas" }, { "aspecto", "Aspecto" }, { "combate", "Combate" }, { "listas", "Listas" }, { "avanzado", "Avanzado" } }
function O:Page(def) table.insert(self.defs, def); return def end

-------------------------------------------------------------------------------
-- Ventana
-------------------------------------------------------------------------------
local function NavRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(28)
  r.sel = UI.Tex(r, "BACKGROUND", C.accent, 0.14); r.sel:SetAllPoints(); r.sel:Hide()
  r.bar = UI.Tex(r, "ARTWORK", C.accent); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3); r.bar:Hide()
  r.hl = UI.Tex(r, "BORDER", { 1, 1, 1 }, 0.05); r.hl:SetAllPoints(); r.hl:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 14, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.text = UI.Text(r, 12, C.text); r.text:SetPoint("LEFT", r.icon, "RIGHT", 9, 0)
  r.label = UI.Label(r, ""); r.label:SetPoint("BOTTOMLEFT", 14, 4)
  r:SetScript("OnEnter", function(self) if self.def then self.hl:Show() end end)
  r:SetScript("OnLeave", function(self) self.hl:Hide() end)
  r:SetScript("OnClick", function(self) if self.def then O:Open(self.def.key) end end)
  return r
end

function O:RefreshNav()
  local rail = f.rail
  local q = (rail.search:GetText() or ""):lower()
  local y, i = 0, 0
  local function row()
    i = i + 1
    local r = rail.rows[i] or NavRow(rail.list)
    rail.rows[i] = r
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", rail.list, "RIGHT", 0, 0)
    r.icon:Hide(); r.text:Hide(); r.label:Hide(); r.sel:Hide(); r.bar:Hide(); r.def = nil; r:Show()
    return r
  end
  for _, g in ipairs(self.GROUPS) do
    local list = {}
    for _, d in ipairs(self.defs) do
      if d.group == g[1] and (q == "" or d.name:lower():find(q, 1, true) or (d.tags and d.tags:lower():find(q, 1, true))) then list[#list + 1] = d end
    end
    if #list > 0 then
      local r = row(); r:SetHeight(24); r.label:SetText(g[2]:upper()); r.label:Show(); y = y + 24
      for _, d in ipairs(list) do
        r = row(); r:SetHeight(28); r.def = d
        r.icon:SetTexture(d.icon); r.icon:Show(); r.text:SetText(d.name); r.text:Show()
        local on = self.cur == d.key
        if on then r.sel:Show(); r.bar:Show() end
        y = y + 29
      end
      y = y + 4
    end
  end
  for k = i + 1, #rail.rows do rail.rows[k]:Hide() end
  rail.sf:SetContentHeight(y)
end

local function Build()
  f = CreateFrame("Frame", "WargamesPlaterOptions", UIParent)
  f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true); f:SetMovable(true); f:SetResizable(true)
  f:SetMinResize(980, 600); f:SetMaxResize(1600, 1100); f:EnableMouse(true); f:Hide()
  tinsert(UISpecialFrames, "WargamesPlaterOptions")
  f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.98); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.lineHi)
  UI.Shadow(f, 16)
  -- cabecera
  local h = CreateFrame("Frame", nil, f)
  h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("TOPRIGHT", -1, -1); h:SetHeight(HEAD)
  h:EnableMouse(true); h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() f:StartMoving() end)
  h:SetScript("OnDragStop", function() f:StopMovingOrSizing(); O:Save() end)
  h.art = h:CreateTexture(nil, "BACKGROUND"); h.art:SetTexture(M .. "Hero"); h.art:SetAllPoints()
  h.line = UI.Tex(h, "ARTWORK", C.accent, 0.8); h.line:SetHeight(1); h.line:SetPoint("BOTTOMLEFT"); h.line:SetPoint("BOTTOMRIGHT")
  h.logo = h:CreateTexture(nil, "ARTWORK"); h.logo:SetTexture(M .. "Logo"); h.logo:SetSize(70, 70); h.logo:SetPoint("LEFT", 10, 0)
  h.title = UI.Text(h, 24, C.text, nil, nil, "Fonts\\MORPHEUS.TTF"); h.title:SetPoint("TOPLEFT", h.logo, "TOPRIGHT", 10, -12); h.title:SetText("Wargames Plater")
  h.sub = UI.Text(h, 10, C.accent); h.sub:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 2, -4)
  h.close = UI.Button(h, "X", 30, 30, "ghost", function() f:Hide() end); h.close:SetPoint("TOPRIGHT", -10, -10)
  h.test = UI.Button(h, "Recargar placas", 130, 30, "ghost", function() WP:RefreshAll() end); h.test:SetPoint("RIGHT", h.close, "LEFT", -6, 0)
  h.aa = LT:Button(h, { acento = C.accent, texto = C.text, tenue = C.dim, fondo = { 0.06, 0.07, 0.09 } }, true, "Letra y tamaño de esta ventana")
  h.aa:SetSize(34, 30); h.aa:SetPoint("RIGHT", h.test, "LEFT", -6, 0)
  h.prof = UI.Chip(h, "", C.violet); h.prof:SetPoint("RIGHT", h.test, "LEFT", -12, 0)
  f.head = h
  -- barra lateral
  local rail = CreateFrame("Frame", nil, f)
  rail:SetPoint("TOPLEFT", 1, -(HEAD + 1)); rail:SetPoint("BOTTOMLEFT", 1, 1); rail:SetWidth(RAIL)
  rail.bg = UI.Tex(rail, "BACKGROUND", C.rail, 1); rail.bg:SetAllPoints()
  rail.v = UI.Tex(rail, "BORDER", C.line, 1); rail.v:SetPoint("TOPRIGHT"); rail.v:SetPoint("BOTTOMRIGHT"); rail.v:SetWidth(1)
  rail.search = UI.Edit(rail, RAIL - 24, 24, "Buscar opción..."); rail.search:SetPoint("TOPLEFT", 12, -12)
  rail.search.onChange = function() O:RefreshNav() end
  rail.sf, rail.list = UI.Scroll(rail); rail.sf:SetPoint("TOPLEFT", 0, -46); rail.sf:SetPoint("BOTTOMRIGHT", -8, 30)
  rail.rows = {}
  rail.credit = UI.Text(rail, 9, C.faint); rail.credit:SetPoint("BOTTOMLEFT", 12, 10); rail.credit:SetText("v" .. WP.version .. " · Don Arequipa · Comunidad Wargames")
  f.rail = rail
  -- cuerpo
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", RAIL + 20, -(HEAD + 52)); body:SetPoint("BOTTOMRIGHT", -18, 16)
  f.body = body
  f.ptitle = UI.Text(f, 17, C.text); f.ptitle:SetPoint("TOPLEFT", RAIL + 20, -(HEAD + 14))
  f.pdesc = UI.Text(f, 10, C.dim); f.pdesc:SetPoint("TOPLEFT", f.ptitle, "BOTTOMLEFT", 0, -3)
  local grip = CreateFrame("Button", nil, f); grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -3, 3)
  grip.t = UI.Tex(grip, "OVERLAY", C.lineHi, 1); grip.t:SetPoint("BOTTOMRIGHT"); grip.t:SetSize(10, 2)
  grip.t2 = UI.Tex(grip, "OVERLAY", C.lineHi, 1); grip.t2:SetPoint("BOTTOMRIGHT"); grip.t2:SetSize(2, 10)
  grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); O:Save() end)
  f:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el; if self.t < 1 then return end; self.t = 0
    local p = O.pages[O.cur or ""]; if p and p.OnTick then WP.Safe(p.OnTick, p) end
  end)
  local w = WP.global.win
  f:SetSize(w.w or 1120, w.h or 720)
  if w.p then f:SetPoint(w.p, UIParent, w.rp, w.x, w.y) else f:SetPoint("CENTER") end
end

function O:Save()
  local w = WP.global.win
  w.w, w.h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
  local p, _, rp, x, y = f:GetPoint(1)
  w.p, w.rp, w.x, w.y = p, rp, x, y
end

function O:Open(key)
  if not f then Build() end
  local def
  for _, d in ipairs(self.defs) do if d.key == key then def = d end end
  def = def or self.defs[1]
  self.cur = def.key
  f.head.sub:SetText((WP.modern and "MOTOR MODERNO (AWESOMEWOTLK)" or "MOTOR CLÁSICO (SIN AWESOMEWOTLK)") .. "  ·  PLACAS DE NOMBRE PARA 3.3.5")
  f.head.prof:Set("Perfil: " .. (WP.profileName or ""), C.violet)
  f.ptitle:SetText(def.name); f.pdesc:SetText(def.desc or "")
  local page = self.pages[def.key]
  if not page then
    page = CreateFrame("Frame", nil, f.body); page:SetAllPoints(f.body)
    self.pages[def.key] = page
    WP.Safe(def.build, page)
  end
  for k, p in pairs(self.pages) do if k ~= def.key then p:Hide() end end
  f:Show(); page:Show()
  if page.Refresh then WP.Safe(page.Refresh, page) end
  if def.show then WP.Safe(def.show, page) end
  self:RefreshNav()
end
function O:Toggle() if f and f:IsShown() then f:Hide() else self:Open(self.cur) end end
function O:IsShown() return f and f:IsShown() end
function O:Refresh() if f and f:IsShown() then self:Open(self.cur) end end
WP:Listen("PROFILE", function() if f then for _, p in pairs(O.pages) do p:Hide() end; wipe(O.pages); if f:IsShown() then O:Open(O.cur) end end end)

WP:Slash({ "opciones" }, "abre las opciones", function() O:Open() end)

-- Registro común de estilo (lo administra JaidenUI+). "" y 1 son los valores de serie.
do
	local E = _G.WargamesEstilo or {}; _G.WargamesEstilo = E; E.addons = E.addons or {}
	E.addons["WargamesPlater"] = {
		claves = function() return { font = true, letra = true, barra = true, escala = true } end,
		leer = function()
			local g = WP.db and WP.db.general; if not g then return end
			return { font = g.fuente or "", letra = g.multLetra or 1, barra = g.texture ~= WP.DEFAULTS.general.texture and WP.Data.TEXTURES[g.texture] or "", escala = g.globalScale or 1 }
		end,
		poner = function(t)
			local g = WP.db and WP.db.general; if not g then return end
			if t.font then g.fuente = t.font end
			if t.letra then g.multLetra = t.letra end
			if t.escala then g.globalScale = t.escala end
			if t.barra then
				local n = t.barra ~= "" and t.barra or WP.DEFAULTS.general.texture
				g.texture, WP.db.cast.texture = n, n
			end
			for _, k in ipairs({ "font", "letra" }) do if t[k] then LT:Set(k, t[k]) end end      -- también su ventana de opciones
			if WP.Plate then WP:RefreshAll() end
		end,
	}
end
