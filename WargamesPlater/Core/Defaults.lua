--[[ Wargames Plater - Core/Defaults.lua
     Valores por defecto de un perfil. Anclajes: { lado, x, y } con lado = punto del elemento respecto a la barra de vida
     ("TOP", "BOTTOM", "LEFT", "RIGHT", "CENTER", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "INSIDE_LEFT"...). ]]
local _, ns = ...
local WP = ns.WP

local function text(size, side, x, y, extra)
  local t = { show = true, size = size, font = "Fonts\\ARIALN.TTF", outline = "OUTLINE", color = { 1, 1, 1, 1 }, anchor = { side, x or 0, y or 0 }, maxWidth = 0 }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function kind(w, h, extra)
  local k = {
    enabled = true, width = w, height = h, scale = 1,
    onlyName = false, onlyNameOOC = false,         -- «solo nombre» (aliados)
    name = text(11, "TOP_OUT", 0, 2),
    health = text(10, "INSIDE_RIGHT", -3, 0, { format = "percent", decimals = false, showOOC = true }),
    level = text(9, "INSIDE_LEFT", 3, 0, { show = false, alpha = 0.9 }),
    castHeight = 11, castOffset = 0, castShow = true,
    spellName = text(9, "INSIDE_LEFT", 3, 0, { maxWidth = 0 }),
    castTime = text(9, "INSIDE_RIGHT", -3, 0, { format = "restante" }),
    castTarget = text(9, "BOTTOM_OUT", 0, -1, { color = { 0.85, 0.9, 1, 1 } }),
    showBuffs = true, showDebuffs = true, showSpecial = true,
    classColor = true,
    auraOffset = 4,
  }
  for kk, v in pairs(extra or {}) do k[kk] = v end
  return k
end

WP.DEFAULTS = {
  general = {
    fuente = "", multLetra = 1,      -- una sola letra para todos los textos ("" = la de cada uno) y su tamaño
    texture = "Suave", bgTexture = "Liso", bgColor = { 0.05, 0.05, 0.07, 0.85 },
    border = true, borderColor = { 0, 0, 0, 1 }, borderSize = 1,
    globalScale = 1, offsetY = 0,
    healthAnim = true, animTime = 0.2, colorLerp = true,
    numberFormat = "es",              -- "es" (12,3 mil / 1,2 M) | "corto" (12.3K / 1.2M) | "completo"
    shortNames = false, shortNamesLen = 18,
    clickThroughFriends = false,
    updateRate = 0.1,
    showWorldBossIcon = true,
  },
  enemynpc = kind(130, 12, { level = text(9, "INSIDE_LEFT", 3, 0, { show = true, alpha = 0.9 }) }),
  enemyplayer = kind(130, 12),
  friendlynpc = kind(110, 8, { onlyName = true, showBuffs = false, showDebuffs = false }),
  friendlyplayer = kind(110, 8, { onlyNameOOC = true, showBuffs = false }),

  colors = {
    hostile = { 0.85, 0.18, 0.16 }, neutral = { 0.95, 0.80, 0.25 }, friendly = { 0.25, 0.80, 0.30 },
    friendlyPlayer = { 0.30, 0.55, 1.00 }, tapped = { 0.55, 0.55, 0.55 }, focus = { 0.55, 0.35, 1.00 },
    classEnemy = true, classFriend = true,
    unitType = { enabled = false, noOverrideThreat = true, boss = { 0.8, 0.1, 0.7 }, elite = { 0.9, 0.45, 0.1 }, trivial = { 0.6, 0.6, 0.6 } },
    useFocus = true,
    override = false, overrideColor = { 0.85, 0.18, 0.16 },
  },

  threat = {
    enabled = true, role = "auto",       -- "auto" | "tank" | "dps"
    onlyInCombat = true, onNeutral = false, solo = false,
    tank = { aggro = { 0.30, 0.85, 0.35 }, noaggro = { 1.00, 0.25, 0.20 }, pulling = { 1.00, 0.65, 0.15 }, offtank = { 0.60, 0.35, 1.00 } },
    dps = { aggro = { 1.00, 0.25, 0.20 }, noaggro = nil, pulling = { 1.00, 0.65, 0.15 } },
    glow = true, flash = true, colorBar = true,
  },

  target = {
    highlight = true, highlightTexture = "Brillo", highlightColor = { 1, 1, 1 }, highlightAlpha = 0.7,
    arrows = true, arrowsColor = { 1, 0.85, 0.4 }, glow = true, glowColor = { 1, 0.85, 0.4 },
    scale = 1.12, nonTargetAlpha = 0.6, nonTargetCombatOnly = true, outOfCombatAlpha = 1,
    hover = true, hoverAlpha = 0.3,
    focusIndicator = true, focusTexture = "Rayas", focusColor = { 0.55, 0.35, 1.0 },
    rangeEnabled = true, rangeAlpha = 0.5,
    notAffectingCombat = false, notAffectingAlpha = 0.6,
  },

  execute = { enabled = true, auto = true, percent = 20, upper = false, upperPercent = 80, color = { 1, 0.85, 0.3 }, glow = true, alpha = 0.35, colorBar = false },

  cast = {
    enabled = true, texture = "Suave", bgColor = { 0.05, 0.05, 0.07, 0.9 },
    color = { 1.0, 0.75, 0.25 }, channel = { 0.40, 0.85, 0.40 }, noInterrupt = { 0.60, 0.60, 0.65 }, important = { 1.0, 0.30, 0.85 },
    interrupted = { 0.95, 0.15, 0.15 }, finished = { 0.25, 0.85, 0.30 },
    spark = true, sparkColor = { 1, 1, 1, 0.9 }, sparkWidth = 10,
    fade = true, fadeTime = 0.35, icon = true, iconSide = "LEFT", shield = true,
    interruptAuthor = true, interruptAnim = true,
    interruptReadyColors = true, notReady = { 0.55, 0.35, 0.35 }, readyInTime = { 0.95, 0.55, 0.25 },
    cdIcon = true, cdIconSize = 16,
    hideFriendly = false, hideEnemy = false,
    combatLogCasts = true,           -- motor clásico: lanzamientos por el registro de combate
    audioChannel = "Master",
  },
  castColors = {},                   -- [nombre del hechizo] = { enabled, color, rename, audio, important }
  npcColors = {},                    -- [id o nombre] = { enabled, color, rename, scale, onlyName }

  auras = {
    enabled = true, width = 24, height = 16, perRow = 8, grow = "CENTER", padding = 2, offsetY = 4,
    width2 = 20, height2 = 14, secondRowBuffs = true,
    timer = true, timerSize = 11, decimals = false, stackSize = 10, alpha = 1,
    borderByType = true, pandemicColor = true, pandemicGlow = false, dispelGlow = true,
    consolidate = false, sort = true, max = 0, tooltip = false, swipe = true,
    auto = { mineDebuffs = true, unitBuffs = true, dispellable = true, enrage = true, cc = true, otherPlayers = false, hidePermanent = true, onFriends = false },
    mode = "auto",                   -- "auto" | "manual"
    tracked = { buffs = {}, debuffs = {} }, banned = { buffs = {}, debuffs = {} },
    special = { enabled = true, list = {}, mine = {}, size = 26, cc = true, purge = false, enrage = false, offensive = false, defensive = false, casterName = true },
    colors = {},                     -- [nombre del aura] = { color, onlyMine }
    ghost = { enabled = false, list = {}, alpha = 0.4, onlyCombat = true },
  },

  indicators = {
    raidMark = true, raidMarkSize = 20, raidMarkAnchor = { "LEFT_OUT", -4, 0 },
    elite = true, rare = true, boss = true, pet = false, enemyClass = false, friendClass = false, faction = false,
    size = 12, anchor = { "INSIDE_LEFT", -2, 0 },
    quest = true, questColor = { 1, 0.82, 0.2 },
  },

  resources = { enabled = true, scale = 1, offsetY = 3, color = { 1, 0.85, 0.2 }, runes = true },
  bossmods = { enabled = true, size = 24, offsetY = 22, text = true, glow = true, maxIcons = 3 },
  interrupts = { enabled = true },
  personal = { enabled = false, width = 160, height = 10, offsetY = -140, power = true, showName = false },

  cvars = {
    autoEnemy = false, enemyInCombat = true, enemyOutCombat = true,
    autoFriend = false, friendInCombat = false, friendOutCombat = true,
    saved = {},
    hideGameNames = true,            -- apagar los nombres del juego donde ya hay placas (si no, salen dos veces)
    gameNames = {},                  -- valores que tenían antes, para devolverlos
  },

  scripts = {},                      -- lista: { name, kind ("aura"|"cast"|"npc"), triggers = {}, code = { constructor, onshow, onupdate, onhide, init }, enabled, desc, icon, author, revision, options }
  mods = {},                         -- lista: { name, hooks = { ["Nameplate Added"] = "código", ... }, enabled, desc, author, revision }
  libraryVersion = 0,
  animations = {},                   -- [nombre del hechizo] = { enabled, effects = { { kind, duration, amount } } }
  performance = { throttle = 0.1, scriptThrottle = 0.1 },
}
