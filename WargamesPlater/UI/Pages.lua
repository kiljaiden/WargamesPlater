--[[ Wargames Plater - UI/Pages.lua
     Páginas de opciones descritas como formularios: Inicio, General, los cuatro tipos de placa, Colores, Amenaza,
     Objetivo, Indicadores y ejecución, Lanzamientos, Auras, Recursos y boss mods, Barra personal y Motor. ]]
local _, ns = ...
local WP = ns.WP
local UI = WP.UI
local C = UI.C
local D = WP.Data
local O = WP.Options

local TEX = {}
for _, n in ipairs(D.TEXTURE_LIST) do TEX[#TEX + 1] = { n, n } end
-- las propias y todas las de SharedMedia
do
  local base = TEX
  TEX = function()
    local l, LSM = {}, LibStub and LibStub("LibSharedMedia-3.0", true)
    for _, x in ipairs(base) do l[#l + 1] = x end
    for _, n in ipairs(LSM and LSM:List("statusbar") or {}) do if not rawget(D.TEXTURES, n) then l[#l + 1] = { n, n } end end
    return l
  end
end
local function FUENTES() return ns.Letra.FontList(true) end
local function FUENTESG() local l = FUENTES(); table.insert(l, 1, { "", "La de cada texto" }); return l end
local HL = { { "Brillo", "Brillo" }, { "Barra", "Barra" }, { "Rayas", "Rayas" } }
local function pct(v) return ("%d%%"):format(v * 100 + 0.5) end

-------------------------------------------------------------------------------
-- Inicio
-------------------------------------------------------------------------------
O:Page({ key = "inicio", name = "Inicio", group = "inicio", icon = "Interface\\Icons\\INV_Misc_Book_09", desc = "Estado del motor, avisos y accesos rápidos.",
  build = function(page)
    local st = UI.Card(page, "Motor", "Interface\\Icons\\INV_Misc_Gear_08")
    st:SetPoint("TOPLEFT"); st:SetPoint("RIGHT", page, "CENTER", -7, 0); st:SetHeight(230)
    page.motor = UI.Text(st, 11, C.text); page.motor:SetPoint("TOPLEFT", 16, -46); page.motor:SetPoint("RIGHT", -16, 0); page.motor:SetJustifyV("TOP")
    local q = UI.Card(page, "Accesos rápidos", "Interface\\Icons\\Spell_Nature_TimeStop")
    q:SetPoint("TOPRIGHT"); q:SetPoint("LEFT", page, "CENTER", 7, 0); q:SetHeight(230)
    local y = -46
    for _, b in ipairs({
      { "Mostrar u ocultar placas enemigas", function() WP.CVars:ToggleEnemies() end },
      { "Mostrar u ocultar placas aliadas", function() WP.CVars:ToggleFriends() end },
      { "Diseñador visual", function() O:Open("disenador") end },
      { "Scripts", function() O:Open("scripts") end },
      { "Perfiles e importar", function() O:Open("perfiles") end },
    }) do
      local bt = UI.Button(q, b[1], 260, 26, "ghost", b[2]); bt:SetPoint("TOPLEFT", 16, y); y = y - 32
    end
    local w = UI.Card(page, "Avisos", "Interface\\Icons\\Spell_Holy_InnerFire")
    w:SetPoint("TOPLEFT", st, "BOTTOMLEFT", 0, -14); w:SetPoint("BOTTOMRIGHT")
    page.warn = UI.Text(w, 11, C.text); page.warn:SetPoint("TOPLEFT", 16, -46); page.warn:SetPoint("RIGHT", -16, 0); page.warn:SetJustifyV("TOP")
    page.elv = UI.Button(w, "Apagar las placas de ElvUI y recargar", 300, 28, "primary", function()
      if ElvUI and ElvUI[1] and ElvUI[1].private and ElvUI[1].private.nameplates then ElvUI[1].private.nameplates.enable = false; ReloadUI() end
    end)
    page.elv:SetPoint("BOTTOMLEFT", 16, 16); page.elv:Hide()
  end,
  show = function(page)
    local n = 0; for _ in pairs(WP.active) do n = n + 1 end
    page.motor:SetText((WP.modern and "|cff66e07aMotor moderno|r: el cliente tiene AwesomeWotlk. Cada placa es una unidad (nameplateN): vida, auras y lanzamientos exactos en todas."
      or "|cffffb340Motor clásico|r: el cliente no tiene AwesomeWotlk. Las placas se leen de las del juego; tu objetivo, foco y ratón dan datos exactos y el resto llega por el registro de combate (auras y lanzamientos).")
      .. "\n\nPlacas visibles ahora: |cffe8464a" .. n .. "|r\nPlacas enemigas: " .. (GetCVar("nameplateShowEnemies") == "1" and "sí" or "no")
      .. " · aliadas: " .. (GetCVar("nameplateShowFriends") == "1" and "sí" or "no")
      .. "\n\nPerfil: |cff73a8ff" .. WP.profileName .. "|r")
    local warns = {}
    local elv = ElvUI and ElvUI[1] and ElvUI[1].private and ElvUI[1].private.nameplates and ElvUI[1].private.nameplates.enable
    if elv then warns[#warns + 1] = "|cffff5c57ElvUI tiene sus placas encendidas|r: las dos se pisan. Apágalas con el botón de abajo." end
    for _, a in ipairs({ "TidyPlates", "Aloft", "KuiNameplates", "Plater", "dNamePlates", "caelNamePlates" }) do
      if IsAddOnLoaded(a) then warns[#warns + 1] = "|cffffb340" .. a .. " está cargado|r: desactívalo para no tener dos placas." end
    end
    if not WP.modern then warns[#warns + 1] = "Consejo: con AwesomeWotlk instalado en el cliente, Wargames Plater usa el motor moderno solo (más datos y más exactos)." end
    page.warn:SetText(#warns > 0 and table.concat(warns, "\n\n") or "|cff66e07aSin avisos.|r")
    if elv then page.elv:Show() else page.elv:Hide() end
  end,
  OnTick = nil,
})

-------------------------------------------------------------------------------
-- General
-------------------------------------------------------------------------------
O:Page({ key = "general", name = "General", group = "aspecto", icon = "Interface\\Icons\\INV_Misc_Gear_01", desc = "Texturas, borde, escala, animaciones y números.",
  build = function(page)
    O.Form(page, {
      { "header", "Barras" },
      { "choice", "Una sola letra para todos los textos", "general.fuente", FUENTESG },
      { "slider", "Tamaño de todas las letras", "general.multLetra", 0.7, 1.6, 0.05, pct },
      { "choice", "Textura de la vida", "general.texture", TEX },
      { "choice", "Textura del fondo", "general.bgTexture", TEX },
      { "color", "Color del fondo", "general.bgColor" },
      { "toggle", "Borde", "general.border" },
      { "color", "Color del borde", "general.borderColor" },
      { "slider", "Grosor del borde", "general.borderSize", 1, 3, 1 },
      { "header", "Tamaño y posición" },
      { "slider", "Escala de todas las placas", "general.globalScale", 0.5, 2, 0.05, pct },
      { "slider", "Subir o bajar las placas", "general.offsetY", -40, 40, 1 },
      { "header", "Animaciones" },
      { "toggle", "Vida animada", "general.healthAnim", "La barra baja y sube suave en vez de saltar." },
      { "slider", "Duración de la animación", "general.animTime", 0.05, 1, 0.05, function(v) return ("%.2f s"):format(v) end },
      { "toggle", "Fundido de color", "general.colorLerp", "Los cambios de color (amenaza, ejecución...) se funden." },
      { "header", "Números y nombres" },
      { "choice", "Formato de números", "general.numberFormat", { { "es", "12,3 mil · 1,2 M" }, { "corto", "12.3K · 1.2M" }, { "completo", "12345" } } },
      { "toggle", "Acortar nombres largos", "general.shortNames", "«Caballero de la Muerte de Ébano» → «C. de la M. de Ébano»." },
      { "slider", "Largo a partir del que se acorta", "general.shortNamesLen", 8, 40, 1 },
    })
  end })

-------------------------------------------------------------------------------
-- Tipos de placa
-------------------------------------------------------------------------------
local FORMATS = { { "percent", "Porcentaje" }, { "value", "Vida" }, { "both", "Vida · porcentaje" }, { "valuemax", "Vida / máxima" }, { "deficit", "Lo que falta" } }
local function TextBlock(kind, key, title, extra)
  local p = kind .. "." .. key
  local t = {
    { "header", title },
    { "toggle", "Mostrar", p .. ".show" },
    { "slider", "Tamaño", p .. ".size", 6, 24, 1 },
    { "choice", "Fuente", p .. ".font", FUENTES },
    { "choice", "Borde de la letra", p .. ".outline", D.OUTLINES },
    { "color", "Color", p .. ".color" },
    { "choice", "Posición", p .. ".anchor.1", D.SIDES },
    { "slider", "Mover a los lados", p .. ".anchor.2", -60, 60, 1 },
    { "slider", "Mover arriba o abajo", p .. ".anchor.3", -40, 40, 1 },
  }
  for _, e in ipairs(extra or {}) do t[#t + 1] = e end
  return t
end
for _, kd in ipairs(D.KINDS) do
  local k = kd[1]
  O:Page({ key = k, name = kd[2], group = "placas", icon = (k:find("enemy") and "Interface\\Icons\\Ability_DualWield") or "Interface\\Icons\\Spell_Holy_PrayerOfHealing",
    desc = "Tamaño, textos, barra de lanzamiento y auras de este tipo de placa.", tags = "nombre vida nivel lanzamiento",
    build = function(page)
      local items = {
        { "header", "Placa" },
        { "toggle", "Usar Wargames Plater en estas placas", k .. ".enabled" },
        { "slider", "Ancho", k .. ".width", 40, 300, 1 },
        { "slider", "Alto", k .. ".height", 2, 40, 1 },
        { "slider", "Escala", k .. ".scale", 0.5, 2, 0.05, pct },
        { "toggle", "Solo el nombre", k .. ".onlyName", "Sin barra de vida (aliados que no necesitas ver)." },
        { "toggle", "Solo el nombre fuera de combate", k .. ".onlyNameOOC" },
        { "toggle", "Color de clase", k .. ".classColor", "Jugadores con el color de su clase." },
      }
      for _, e in ipairs(TextBlock(k, "name", "Nombre")) do items[#items + 1] = e end
      for _, e in ipairs(TextBlock(k, "health", "Vida", { { "choice", "Formato", k .. ".health.format", FORMATS }, { "toggle", "Con decimales", k .. ".health.decimals" }, { "toggle", "Mostrar con la vida llena fuera de combate", k .. ".health.showOOC" } })) do items[#items + 1] = e end
      for _, e in ipairs(TextBlock(k, "level", "Nivel")) do items[#items + 1] = e end
      local cast = {
        { "header", "Barra de lanzamiento" },
        { "toggle", "Mostrar", k .. ".castShow" },
        { "slider", "Alto", k .. ".castHeight", 4, 30, 1 },
        { "slider", "Separación de la vida", k .. ".castOffset", -10, 30, 1 },
      }
      for _, e in ipairs(cast) do items[#items + 1] = e end
      for _, e in ipairs(TextBlock(k, "spellName", "Nombre del hechizo")) do items[#items + 1] = e end
      for _, e in ipairs(TextBlock(k, "castTime", "Tiempo del lanzamiento", { { "choice", "Formato", k .. ".castTime.format", { { "restante", "Lo que falta" }, { "total", "Pasado / total" } } } })) do items[#items + 1] = e end
      for _, e in ipairs(TextBlock(k, "castTarget", "Objetivo del lanzamiento")) do items[#items + 1] = e end
      for _, e in ipairs({ { "header", "Auras" }, { "toggle", "Debilitaciones", k .. ".showDebuffs" }, { "toggle", "Beneficios", k .. ".showBuffs" },
                           { "toggle", "Fila especial", k .. ".showSpecial" }, { "slider", "Separación de las auras", k .. ".auraOffset", -20, 40, 1 } }) do items[#items + 1] = e end
      O.Form(page, items)
    end })
end

-------------------------------------------------------------------------------
-- Colores
-------------------------------------------------------------------------------
O:Page({ key = "colores", name = "Colores", group = "aspecto", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01", desc = "Color de la barra según quién es.",
  build = function(page)
    O.Form(page, {
      { "header", "Reacción" },
      { "color", "Enemigo", "colors.hostile" }, { "color", "Neutral", "colors.neutral" },
      { "color", "PNJ aliado", "colors.friendly" }, { "color", "Jugador aliado", "colors.friendlyPlayer" },
      { "color", "No es tuyo (otro lo golpeó antes)", "colors.tapped" },
      { "header", "Clase" },
      { "toggle", "Enemigos con color de clase", "colors.classEnemy" }, { "toggle", "Aliados con color de clase", "colors.classFriend" },
      { "header", "Foco" },
      { "toggle", "Color propio para tu foco", "colors.useFocus" }, { "color", "Color del foco", "colors.focus" },
      { "header", "Tipo de PNJ" },
      { "toggle", "Colorear por tipo", "colors.unitType.enabled", "Jefes, élites y menores con su propio color." },
      { "toggle", "Sin pisar la amenaza", "colors.unitType.noOverrideThreat" },
      { "color", "Jefe", "colors.unitType.boss" }, { "color", "Élite", "colors.unitType.elite" }, { "color", "Menor", "colors.unitType.trivial" },
      { "header", "Un solo color" },
      { "toggle", "Todos los enemigos del mismo color", "colors.override" }, { "color", "Ese color", "colors.overrideColor" },
    })
  end })

-------------------------------------------------------------------------------
-- Amenaza
-------------------------------------------------------------------------------
O:Page({ key = "amenaza", name = "Amenaza", group = "combate", icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance", desc = "Colores y brillo según quién tiene al enemigo.",
  build = function(page)
    O.Form(page, {
      { "header", "General" },
      { "toggle", "Activada", "threat.enabled" },
      { "choice", "Tu papel", "threat.role", { { "auto", "Automático (actitud, forma, Furia recta, presencia)" }, { "tank", "Tanque" }, { "dps", "Daño o sanador" } } },
      { "toggle", "Solo en combate", "threat.onlyInCombat" }, { "toggle", "También en neutrales", "threat.onNeutral" },
      { "toggle", "También yendo solo", "threat.solo" },
      { "toggle", "Colorear la barra", "threat.colorBar" }, { "toggle", "Brillo detrás", "threat.glow" }, { "toggle", "Destello si va mal", "threat.flash" },
      { "header", "Tanque" },
      { "color", "Lo tienes", "threat.tank.aggro" }, { "color", "Te lo están quitando", "threat.tank.pulling" },
      { "color", "Lo tiene otro (sin ser tanque)", "threat.tank.noaggro" }, { "color", "Lo tiene otro tanque", "threat.tank.offtank" },
      { "header", "Daño o sanador" },
      { "color", "Te ataca a ti", "threat.dps.aggro" }, { "color", "Estás a punto de quitárselo", "threat.dps.pulling" },
    })
  end })

-------------------------------------------------------------------------------
-- Objetivo
-------------------------------------------------------------------------------
O:Page({ key = "objetivo", name = "Objetivo, ratón y foco", group = "combate", icon = "Interface\\Icons\\Ability_Hunter_SniperShot", desc = "Cómo se distingue tu objetivo y cómo se ven las demás.",
  build = function(page)
    O.Form(page, {
      { "header", "Objetivo" },
      { "toggle", "Resalte bajo la barra", "target.highlight" }, { "choice", "Forma del resalte", "target.highlightTexture", HL },
      { "color", "Color del resalte", "target.highlightColor" }, { "slider", "Intensidad", "target.highlightAlpha", 0.1, 1, 0.05, pct },
      { "toggle", "Flechas a los lados", "target.arrows" }, { "color", "Color de las flechas", "target.arrowsColor" },
      { "toggle", "Brillo alrededor", "target.glow" }, { "color", "Color del brillo", "target.glowColor" },
      { "slider", "Tamaño del objetivo", "target.scale", 1, 1.6, 0.01, pct },
      { "header", "Las demás" },
      { "slider", "Opacidad de las que no son tu objetivo", "target.nonTargetAlpha", 0.1, 1, 0.05, pct },
      { "toggle", "Solo en combate", "target.nonTargetCombatOnly" },
      { "toggle", "Más transparentes fuera de tu alcance", "target.rangeEnabled" }, { "slider", "Opacidad fuera de alcance", "target.rangeAlpha", 0.1, 1, 0.05, pct },
      { "toggle", "Atenuar a los que no luchan (en combate)", "target.notAffectingCombat" }, { "slider", "Opacidad", "target.notAffectingAlpha", 0.1, 1, 0.05, pct },
      { "header", "Ratón y foco" },
      { "toggle", "Resaltar al pasar el ratón", "target.hover" }, { "slider", "Intensidad", "target.hoverAlpha", 0.05, 0.8, 0.05, pct },
      { "toggle", "Marca del foco", "target.focusIndicator" }, { "choice", "Forma", "target.focusTexture", HL }, { "color", "Color", "target.focusColor" },
    })
  end })

-------------------------------------------------------------------------------
-- Indicadores y ejecución
-------------------------------------------------------------------------------
O:Page({ key = "indicadores", name = "Indicadores y ejecución", group = "aspecto", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", desc = "Marcas de banda, iconos de tipo, misiones y zona de ejecución.",
  build = function(page)
    O.Form(page, {
      { "header", "Marca de banda" },
      { "toggle", "Mostrar", "indicators.raidMark" }, { "slider", "Tamaño", "indicators.raidMarkSize", 8, 48, 1 },
      { "choice", "Posición", "indicators.raidMarkAnchor.1", D.SIDES },
      { "slider", "Mover a los lados", "indicators.raidMarkAnchor.2", -60, 60, 1 }, { "slider", "Mover arriba o abajo", "indicators.raidMarkAnchor.3", -40, 40, 1 },
      { "header", "Iconos" },
      { "toggle", "Jefe", "indicators.boss" }, { "toggle", "Élite", "indicators.elite" }, { "toggle", "Raro", "indicators.rare" },
      { "toggle", "Clase de los enemigos", "indicators.enemyClass" }, { "toggle", "Clase de los aliados", "indicators.friendClass" },
      { "slider", "Tamaño", "indicators.size", 6, 32, 1 }, { "choice", "Posición", "indicators.anchor.1", D.SIDES },
      { "toggle", "Objetivos de misión", "indicators.quest", "Un signo junto al nombre de los PNJ que te piden en una misión." },
      { "header", "Ejecución" },
      { "toggle", "Marcar la zona de ejecución", "execute.enabled" },
      { "toggle", "Según tu clase", "execute.auto", "Guerrero, paladín y cazador 20 %, brujo y druida 25 %..." },
      { "slider", "Porcentaje (si no es según tu clase)", "execute.percent", 5, 50, 1, function(v) return v .. "%" end },
      { "color", "Color", "execute.color" }, { "slider", "Intensidad", "execute.alpha", 0.1, 1, 0.05, pct },
      { "toggle", "Pintar toda la barra al entrar en ejecución", "execute.colorBar" },
    })
  end })

-------------------------------------------------------------------------------
-- Lanzamientos
-------------------------------------------------------------------------------
O:Page({ key = "lanzamientos", name = "Barra de lanzamiento", group = "combate", icon = "Interface\\Icons\\Spell_Holy_HolyBolt", desc = "Colores, chispa, escudo, interrupciones y quién cortó.",
  build = function(page)
    O.Form(page, {
      { "header", "General" },
      { "toggle", "Activada", "cast.enabled" }, { "choice", "Textura", "cast.texture", TEX }, { "color", "Fondo", "cast.bgColor" },
      { "toggle", "Ocultar en aliados", "cast.hideFriendly" }, { "toggle", "Ocultar en enemigos", "cast.hideEnemy" },
      { "toggle", "Icono del hechizo", "cast.icon" }, { "choice", "Lado del icono", "cast.iconSide", { { "LEFT", "Izquierda" }, { "RIGHT", "Derecha" } } },
      { "toggle", "Escudo si no se puede cortar", "cast.shield" },
      { "toggle", "Chispa", "cast.spark" }, { "color", "Color de la chispa", "cast.sparkColor" },
      { "toggle", "Fundido al acabar", "cast.fade" }, { "slider", "Duración del fundido", "cast.fadeTime", 0.1, 1.5, 0.05, function(v) return ("%.2f s"):format(v) end },
      { "header", "Colores" },
      { "color", "Lanzando", "cast.color" }, { "color", "Canalizando", "cast.channel" }, { "color", "No se puede cortar", "cast.noInterrupt" },
      { "color", "Importante", "cast.important" }, { "color", "Cortado", "cast.interrupted" }, { "color", "Terminado", "cast.finished" },
      { "header", "Interrupciones" },
      { "toggle", "Decir quién lo cortó", "cast.interruptAuthor" }, { "toggle", "Destello al cortarlo", "cast.interruptAnim" },
      { "toggle", "Color según tu interrupción", "cast.interruptReadyColors", "Gris si tu interrupción no está lista; naranja si lo estará antes de que acabe." },
      { "color", "No lista", "cast.notReady" }, { "color", "Lista a tiempo", "cast.readyInTime" },
      { "toggle", "Icono de tu interrupción", "cast.cdIcon" }, { "slider", "Tamaño", "cast.cdIconSize", 10, 32, 1 },
      { "header", "Motor clásico" },
      { "toggle", "Lanzamientos por el registro de combate", "cast.combatLogCasts", "Sin AwesomeWotlk, muestra los lanzamientos de enemigos que no son tu objetivo." },
      { "note", "Colores, nombres nuevos y sonidos por hechizo: página «Colores de lanzamientos»." },
    })
  end })

-------------------------------------------------------------------------------
-- Auras (general)
-------------------------------------------------------------------------------
O:Page({ key = "auras", name = "Auras", group = "combate", icon = "Interface\\Icons\\Spell_Shadow_CurseOfTounges", desc = "Tamaños, filtros automáticos, fila especial, pandemia y brillo.",
  build = function(page)
    O.Form(page, {
      { "header", "Iconos" },
      { "toggle", "Activadas", "auras.enabled" },
      { "slider", "Ancho", "auras.width", 10, 50, 1 }, { "slider", "Alto", "auras.height", 8, 50, 1 },
      { "slider", "Por fila", "auras.perRow", 1, 20, 1 }, { "slider", "Separación", "auras.padding", 0, 10, 1 },
      { "choice", "Crecen hacia", "auras.grow", { { "CENTER", "Desde el centro" }, { "LEFT", "La izquierda" }, { "RIGHT", "La derecha" } } },
      { "slider", "Altura sobre la placa", "auras.offsetY", -20, 40, 1 },
      { "toggle", "Beneficios en una segunda fila", "auras.secondRowBuffs" },
      { "slider", "Ancho (segunda fila)", "auras.width2", 10, 50, 1 }, { "slider", "Alto (segunda fila)", "auras.height2", 8, 50, 1 },
      { "toggle", "Tiempo", "auras.timer" }, { "slider", "Tamaño del tiempo", "auras.timerSize", 6, 20, 1 }, { "toggle", "Décimas por debajo de 10 s", "auras.decimals" },
      { "slider", "Tamaño de las acumulaciones", "auras.stackSize", 6, 20, 1 },
      { "toggle", "Barrido de duración", "auras.swipe" }, { "toggle", "Texto de ayuda al pasar el ratón", "auras.tooltip" },
      { "toggle", "Borde por tipo (magia, maldición...)", "auras.borderByType" },
      { "toggle", "Tiempo en rojo en pandemia (último 30 %)", "auras.pandemicColor" }, { "toggle", "Brillo en pandemia", "auras.pandemicGlow" },
      { "toggle", "Brillo si se puede robar o purgar", "auras.dispelGlow" },
      { "toggle", "Juntar las repetidas", "auras.consolidate" }, { "toggle", "Ordenar por lo que les queda", "auras.sort" },
      { "slider", "Máximo (0 = sin límite)", "auras.max", 0, 20, 1 },
      { "header", "Qué se ve" },
      { "choice", "Modo", "auras.mode", { { "auto", "Automático (y tus listas)" }, { "manual", "Solo mis listas" } } },
      { "toggle", "Tus debilitaciones", "auras.auto.mineDebuffs" }, { "toggle", "Debilitaciones de otros jugadores", "auras.auto.otherPlayers" },
      { "toggle", "Beneficios propios de los PNJ", "auras.auto.unitBuffs" }, { "toggle", "Robables o purgables", "auras.auto.dispellable" },
      { "toggle", "Iras", "auras.auto.enrage" }, { "toggle", "Control de masas", "auras.auto.cc" },
      { "toggle", "Ocultar las permanentes", "auras.auto.hidePermanent" }, { "toggle", "Beneficios en aliados", "auras.auto.onFriends" },
      { "header", "Fila especial (a la derecha)" },
      { "toggle", "Activada", "auras.special.enabled" }, { "slider", "Tamaño", "auras.special.size", 12, 50, 1 },
      { "toggle", "Control de masas", "auras.special.cc" }, { "toggle", "Purgables", "auras.special.purge" }, { "toggle", "Iras", "auras.special.enrage" },
      { "toggle", "Ofensivos de jugadores (JcJ)", "auras.special.offensive" }, { "toggle", "Defensivos de jugadores (JcJ)", "auras.special.defensive" },
      { "toggle", "Nombre de quien lo puso", "auras.special.casterName" },
      { "note", "Listas de auras seguidas, prohibidas, especiales, colores por aura y auras fantasma: página «Listas de auras»." },
    })
  end })

-------------------------------------------------------------------------------
-- Recursos, boss mods y barra personal
-------------------------------------------------------------------------------
O:Page({ key = "extras", name = "Recursos y boss mods", group = "combate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", desc = "Puntos de combo y runas en tu objetivo, temporizadores de DBM sobre el jefe y barra personal.",
  build = function(page)
    O.Form(page, {
      { "header", "Recursos en la placa del objetivo" },
      { "toggle", "Puntos de combo (pícaro, druida) y runas (caballero de la muerte)", "resources.enabled" },
      { "toggle", "Runas", "resources.runes" }, { "slider", "Escala", "resources.scale", 0.5, 2, 0.05, pct },
      { "slider", "Altura", "resources.offsetY", -20, 40, 1 }, { "color", "Color de los puntos de combo", "resources.color" },
      { "header", "Boss mods (DBM)" },
      { "toggle", "Temporizadores de DBM sobre la placa del jefe", "bossmods.enabled" },
      { "slider", "Tamaño", "bossmods.size", 12, 48, 1 }, { "slider", "Altura", "bossmods.offsetY", -20, 80, 1 },
      { "slider", "Cuántos a la vez", "bossmods.maxIcons", 1, 6, 1 }, { "toggle", "Texto del temporizador", "bossmods.text" }, { "toggle", "Brillo en los últimos 5 s", "bossmods.glow" },
      { "header", "Barra personal" },
      { "toggle", "Mostrar tu vida y poder bajo el personaje", "personal.enabled" },
      { "slider", "Ancho", "personal.width", 60, 300, 1 }, { "slider", "Alto", "personal.height", 4, 30, 1 },
      { "slider", "Altura en la pantalla", "personal.offsetY", -400, 100, 1 }, { "toggle", "Barra de poder", "personal.power" },
    })
  end })

-------------------------------------------------------------------------------
-- Motor y variables del juego
-------------------------------------------------------------------------------
O:Page({ key = "motor", name = "Motor y variables", group = "avanzado", icon = "Interface\\Icons\\INV_Misc_Gear_08", desc = "Placas solas según el combate, ajustes de AwesomeWotlk y rendimiento.",
  build = function(page)
    local items = {
      { "header", "Nombres del juego" },
      { "toggle", "Quitar el nombre del juego encima de la cabeza cuando la placa ya lo pone (si no, sale dos veces)", "cvars.hideGameNames", onChange = function() WP.CVars.GameNames() end },
      { "header", "Mostrar placas solas" },
      { "toggle", "Enemigas según el combate", "cvars.autoEnemy" }, { "toggle", "Enemigas en combate", "cvars.enemyInCombat" }, { "toggle", "Enemigas fuera de combate", "cvars.enemyOutCombat" },
      { "toggle", "Aliadas según el combate", "cvars.autoFriend" }, { "toggle", "Aliadas en combate", "cvars.friendInCombat" }, { "toggle", "Aliadas fuera de combate", "cvars.friendOutCombat" },
      { "header", "Rendimiento" },
      { "slider", "Cada cuánto se actualizan", "performance.throttle", 0.03, 0.5, 0.01, function(v) return ("%.2f s"):format(v) end },
      { "header", "AwesomeWotlk" },
    }
    if WP.modern then
      for _, cv in ipairs(WP.CVars.AWESOME) do
        if WP.CVars:Has(cv[1]) then
          items[#items + 1] = { "custom", 44, function(ctl)
            local l = UI.Label(ctl, cv[2]); l:SetPoint("TOPLEFT")
            local s = UI.Slider(ctl, 220, cv[3], cv[4], cv[5], tonumber(WP.CVars:Get(cv[1])) or cv[3], function(v) WP.CVars:Set(cv[1], v) end)
            s:SetPoint("TOPLEFT", 0, -18)
          end, full = false }
        end
      end
    else
      items[#items + 1] = { "note", "Este cliente no tiene AwesomeWotlk. Con él tendrías distancia de placas hasta 200 m, apilado, pegar al borde, transparencia si no están a la vista y el motor moderno." }
    end
    O.Form(page, items)
  end })
