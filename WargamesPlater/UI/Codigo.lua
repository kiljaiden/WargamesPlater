--[[ Wargames Plater - UI/Codigo.lua
     Editores de Scripts (por aura, lanzamiento o PNJ) y de Mods (ganchos): nombre, tipo, disparadores, descripción,
     código por función o gancho, valores de sus opciones, y botones para guardar, comprobar, exportar, compartir con
     el grupo, duplicar y borrar. ]]
local _, ns = ...
local WP = ns.WP
local UI = WP.UI
local C = UI.C
local U = WP.Util
local O = WP.Options

local TEMPLATE = "function(self, unit, uf, env, cfg)\n  \nend"
local MOD_TEMPLATE = "function(mod, uf, unit, env)\n  \nend"
local FUNC_NAMES = { init = "Al cargar", constructor = "Al crearse", onshow = "Al empezar", onupdate = "Mientras dura", onhide = "Al acabar" }
local KINDS = { { "aura", "Aura" }, { "cast", "Lanzamiento" }, { "npc", "PNJ" } }

local function Editor(page, isMod)
  local listKey = isMod and "mods" or "scripts"
  local function items() return WP.db[listKey] end
  local function cur() return items()[page.sel or 0] end

  local left = UI.Card(page, isMod and "Mods" or "Scripts")
  left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(270)
  local nb = UI.ButtonRow(left, {
    { "Nuevo", "primary", function()
      local item = isMod and { name = "Mod nuevo", enabled = true, hooks = { ["Nameplate Updated"] = MOD_TEMPLATE }, desc = "" }
        or { name = "Script nuevo", kind = "aura", enabled = true, triggers = {}, code = { onshow = TEMPLATE, onupdate = TEMPLATE, onhide = TEMPLATE }, desc = "" }
      table.insert(items(), item); page.sel = #items(); page:Fill()
    end },
    { "Importar", "ghost", function() UI.CopyBox("Pega el texto del " .. (isMod and "mod" or "script"), "", function(t)
      local kind, data = U.Import(t)
      if not kind or type(data) ~= "table" then WP:Print(data or "texto no válido") return end
      WP.Scripts:Add(kind == "mod" and "mod" or "script", data); page:Fill()
    end, "Importar") end },
  }, 24)
  nb[1]:SetPoint("TOPLEFT", 14, -42)
  page.list = UI.List(left, 34, function(r)
    r.sw = UI.Switch(r, true, function(on) local it = items()[r.index]; if it then it.enabled = on; WP.Scripts:Compile() end end); r.sw:SetPoint("LEFT", 6, 0)
    r.t = UI.Text(r, 11, C.text); r.t:SetPoint("LEFT", r.sw, "RIGHT", 8, 5); r.t:SetPoint("RIGHT", -6, 0)
    r.k = UI.Text(r, 9, C.dim); r.k:SetPoint("LEFT", r.sw, "RIGHT", 8, -7)
    r:SetScript("OnClick", function(self) page.sel = self.index; page.func = nil; page:Fill() end)
  end, function(r, it, i)
    r.sw:SetChecked(it.enabled ~= false); r.t:SetText(it.name or "?")
    r.k:SetText(isMod and "mod" or (it.kind == "aura" and "aura" or it.kind == "cast" and "lanzamiento" or "PNJ"))
    r:SetSelected(i == page.sel)
  end)
  page.list:SetPoint("TOPLEFT", 14, -76); page.list:SetPoint("BOTTOMRIGHT", -18, 14)

  local ed = UI.Card(page); ed:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0); ed:SetPoint("BOTTOMRIGHT")
  page.ed = ed
  ed.name = UI.Field(ed, "Nombre", 220); ed.name:SetPoint("TOPLEFT", 16, -32)
  ed.name.onCommit = function(e) local it = cur(); if it then it.name = e:GetText(); page.list:SetData(items()) end end
  if not isMod then
    local kl = UI.Label(ed, "Se activa con"); kl:SetPoint("TOPLEFT", 252, -16)
    ed.kind = UI.Choice(ed, 150, KINDS, function() local it = cur(); return it and it.kind end, function(v) local it = cur(); if it then it.kind = v; page.list:SetData(items()) end end)
    ed.kind:SetPoint("TOPLEFT", 252, -32)
    ed.trig = UI.Field(ed, "Disparadores: nombres o ids separados por comas", 400); ed.trig:SetPoint("TOPLEFT", 16, -82)
    ed.trig.onCommit = function(e)
      local it = cur(); if not it then return end
      it.triggers = {}
      for p in ((e:GetText() or "") .. ","):gmatch("%s*(.-)%s*,") do if p ~= "" then table.insert(it.triggers, tonumber(p) or p) end end
    end
  end
  ed.desc = UI.Field(ed, "Descripción", isMod and 460 or 240); ed.desc:SetPoint("TOPLEFT", isMod and 252 or 432, isMod and -32 or -82)
  ed.desc.onCommit = function(e) local it = cur(); if it then it.desc = e:GetText() end end
  -- pestañas de funciones / ganchos
  ed.tabs = {}
  ed.tabBar = CreateFrame("Frame", nil, ed); ed.tabBar:SetPoint("TOPLEFT", 16, isMod and -70 or -118); ed.tabBar:SetPoint("RIGHT", -16, 0); ed.tabBar:SetHeight(24)
  ed.code = UI.MultiEdit(ed)
  ed.code:SetPoint("TOPLEFT", ed.tabBar, "BOTTOMLEFT", 0, -6); ed.code:SetPoint("BOTTOMRIGHT", -16, 96)
  ed.code.edit:SetFont("Fonts\\ARIALN.TTF", 12, "")
  ed.code.onCommit = function(t)
    local it = cur(); if not it or not page.func then return end
    if isMod then it.hooks[page.func] = t else it.code = it.code or {}; it.code[page.func] = t end
  end
  ed.help = UI.Text(ed, 9, C.faint); ed.help:SetPoint("TOPLEFT", ed.code, "BOTTOMLEFT", 0, -6); ed.help:SetPoint("RIGHT", -16, 0)
  ed.help:SetText(isMod and "Firma: function(mod, uf, unit, env, ...) — mod: sus opciones; uf: la placa (uf.name, uf.hp, uf.isTarget...); env: tabla propia por placa. Ayudas en WPL: SetColor, SetScale, SetAlpha, Glow, Flash, Text, SendComm."
    or "Firma: function(self, unit, uf, env, cfg) — self: icono del aura, barra de lanzamiento o la placa; cfg: sus opciones. Ayudas en WPL: SetColor, SetScale, SetAlpha, Glow, Flash, Text.")
  ed.opts = CreateFrame("Frame", nil, ed); ed.opts:SetPoint("BOTTOMLEFT", 16, 46); ed.opts:SetPoint("RIGHT", -16, 0); ed.opts:SetHeight(26)
  ed.opts.ctl = {}
  local acts = UI.ButtonRow(ed, {
    { "Guardar y aplicar", "primary", function() ed.code.edit:ClearFocus(); WP.Scripts:Compile(); WP:Print("aplicado.") end },
    { "Exportar", "ghost", function() local it = cur(); if it then UI.CopyBox(it.name, U.Export(isMod and "mod" or "script", it)) end end },
    { "Compartir con el grupo", "ghost", function() local it = cur(); if it then WP.Scripts:Share(isMod and "mod" or "script", it) end end },
    { "Duplicar", "ghost", function() local it = cur(); if it then local c = WP.Copy(it); c.name = it.name .. " (copia)"; table.insert(items(), c); page.sel = #items(); page:Fill() end end },
    { "Borrar", "danger", function() local it = cur(); if it then UI.Confirm("¿Borrar «" .. it.name .. "»?", function() table.remove(items(), page.sel); page.sel = nil; WP.Scripts:Compile(); page:Fill() end) end end },
  }, 26)
  acts[1]:SetPoint("BOTTOMLEFT", 16, 12)

  function page:Fill()
    local list = items()
    self.list:SetData(list)
    self.list:SetEmpty(isMod and "Sin mods." or "Sin scripts.")
    local it = cur()
    UI.Shown(ed, it ~= nil)
    if not it then return end
    ed.name:SetText(it.name or ""); ed.desc:SetText(it.desc or "")
    if not isMod then
      ed.kind:Refresh()
      local t = {}
      for _, x in ipairs(it.triggers or {}) do t[#t + 1] = tostring(x) end
      ed.trig:SetText(table.concat(t, ", "))
    end
    -- pestañas
    local keys = {}
    if isMod then for _, h in ipairs(WP.Scripts.HOOKS) do if (it.hooks and it.hooks[h]) or h == self.func then keys[#keys + 1] = h end end
    else for _, k in ipairs(WP.Scripts.FUNCS) do keys[#keys + 1] = k end end
    self.func = self.func or (isMod and (next(it.hooks or {}) or "Nameplate Updated") or "onshow")
    for _, b in ipairs(ed.tabs) do b:Hide() end
    local prev
    local shown = 0
    for i, k in ipairs(keys) do
      local has = isMod and it.hooks and it.hooks[k] or (not isMod and it.code and it.code[k])
      if not isMod or true then
        local b = ed.tabs[i] or UI.Button(ed.tabBar, "", 80, 22, "ghost")
        ed.tabs[i] = b
        b.text:SetText((isMod and k or FUNC_NAMES[k]) .. (has and " •" or ""))
        UI.Fit(b, 16, 50)
        b:SetActive(k == self.func)
        b:SetScript("OnClick", function()
          ed.code.edit:ClearFocus()
          self.func = k
          local x = cur()
          if isMod then x.hooks = x.hooks or {}; if not x.hooks[k] then x.hooks[k] = MOD_TEMPLATE end
          else x.code = x.code or {}; if not x.code[k] then x.code[k] = k == "init" and "function(cfg)\n  \nend" or TEMPLATE end end
          self:Fill()
        end)
        b:ClearAllPoints()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 3, 0) else b:SetPoint("LEFT") end
        b:Show(); prev = b; shown = shown + 1
      end
    end
    if isMod then
      ed.addHook = ed.addHook or UI.Button(ed.tabBar, "+ Gancho", 80, 22, "ghost")
      ed.addHook:ClearAllPoints(); if prev then ed.addHook:SetPoint("LEFT", prev, "RIGHT", 6, 0) else ed.addHook:SetPoint("LEFT") end
      ed.addHook:SetScript("OnClick", function()
        local menu = { { text = "Añadir gancho", title = true } }
        for _, h in ipairs(WP.Scripts.HOOKS) do
          if not (it.hooks and it.hooks[h]) then menu[#menu + 1] = { text = h, func = function() it.hooks = it.hooks or {}; it.hooks[h] = MOD_TEMPLATE; self.func = h; self:Fill() end } end
        end
        UI.Menu():Open(nil, menu)
      end)
      ed.addHook:Show()
    end
    local code = isMod and (it.hooks or {})[self.func] or (it.code or {})[self.func]
    ed.code.edit:SetText(code or "")
    -- opciones del script
    for _, c in ipairs(ed.opts.ctl) do c:Hide() end
    local x = 0
    it.values = it.values or {}
    for i, o in ipairs(it.options or {}) do
      local c = ed.opts.ctl[i]
      if not c then c = CreateFrame("Frame", nil, ed.opts); c:SetSize(230, 26); ed.opts.ctl[i] = c end
      if c.inner then c.inner:Hide() end
      local v = it.values[o.key]; if v == nil then v = o.default end
      if o.type == "toggle" then
        c.inner = UI.Toggle(c, o.label, nil, function() local vv = it.values[o.key]; if vv == nil then vv = o.default end; return vv end, function(nv) it.values[o.key] = nv; WP.Scripts:Compile() end)
        c.inner:SetPoint("LEFT"); c.inner:SetWidth(220)
      elseif o.type == "number" then
        c.inner = CreateFrame("Frame", nil, c); c.inner:SetAllPoints()
        local l = UI.Text(c.inner, 10, C.dim); l:SetPoint("LEFT"); l:SetText(o.label)
        local s = UI.Slider(c.inner, 90, o.min or 0, o.max or 10, o.step or 1, v, function(nv) it.values[o.key] = nv; WP.Scripts:Compile() end)
        s:SetPoint("LEFT", l, "RIGHT", 6, 0)
      elseif o.type == "color" then
        c.inner = CreateFrame("Frame", nil, c); c.inner:SetAllPoints()
        local sw = O.ColorSwatch(c.inner, function() it.values[o.key] = it.values[o.key] or WP.Copy(o.default); return it.values[o.key] end, function() WP.Scripts:Compile() end)
        sw:SetPoint("LEFT"); local l = UI.Text(c.inner, 10, C.dim); l:SetPoint("LEFT", sw, "RIGHT", 6, 0); l:SetText(o.label)
      end
      if c.inner then c.inner:Show() end
      c:ClearAllPoints(); c:SetPoint("LEFT", x, 0); c:Show(); x = x + 240
    end
  end
end

O:Page({ key = "scripts", name = "Scripts", group = "avanzado", icon = "Interface\\Icons\\INV_Misc_Note_02",
  desc = "Código que se activa con un aura, un lanzamiento o un PNJ. Comparte y recibe scripts del grupo.", tags = "lua codigo script",
  build = function(page) Editor(page, false) end, show = function(page) page:Fill() end })
O:Page({ key = "mods", name = "Mods", group = "avanzado", icon = "Interface\\Icons\\INV_Gizmo_02",
  desc = "Código en ganchos (placa añadida, actualizada, lanzamiento, combate...) que cambia todas las placas.", tags = "lua codigo hook gancho",
  build = function(page) Editor(page, true) end, show = function(page) page:Fill() end })
