--[[ Wargames Plater - Core/Util.lua
     Utilidades: números, colores, anclajes, fuentes, y un serializador propio con texto seguro para copiar y pegar
     (perfiles, scripts y mods): «!WPL1!» + base64 de la tabla serializada. ]]
local _, ns = ...
local WP = ns.WP
local U = {}
WP.Util = U

-------------------------------------------------------------------------------
-- Números
-------------------------------------------------------------------------------
function U.Num(n)
  n = n or 0
  local f = WP.db and WP.db.general.numberFormat or "es"
  if f == "completo" then return tostring(math.floor(n + 0.5)) end
  if f == "corto" then
    if n >= 1e6 then return ("%.1fM"):format(n / 1e6) end
    if n >= 1e3 then return ("%.1fK"):format(n / 1e3) end
    return tostring(math.floor(n + 0.5))
  end
  if n >= 1e6 then return (("%.1f M"):format(n / 1e6):gsub("%.", ",")) end
  if n >= 1e4 then return (("%.1f mil"):format(n / 1e3):gsub("%.", ",")) end
  return tostring(math.floor(n + 0.5))
end

function U.Time(s, decimals)
  if not s or s <= 0 then return "" end
  if s >= 3600 then return ("%dh"):format(math.ceil(s / 3600)) end
  if s >= 60 then return ("%dm"):format(math.ceil(s / 60)) end
  if decimals and s < 10 then return ("%.1f"):format(s) end
  return tostring(math.ceil(s))
end

-------------------------------------------------------------------------------
-- Colores
-------------------------------------------------------------------------------
function U.Hex(c) return ("|cff%02x%02x%02x"):format((c[1] or 1) * 255, (c[2] or 1) * 255, (c[3] or 1) * 255) end
function U.Lerp(a, b, t) return a + (b - a) * t end
function U.SameColor(r, g, b, r2, g2, b2, tol) tol = tol or 0.05; return math.abs(r - r2) < tol and math.abs(g - g2) < tol and math.abs(b - b2) < tol end

-------------------------------------------------------------------------------
-- Anclar un elemento a la barra de vida según { lado, x, y }
-------------------------------------------------------------------------------
local SIDE = {
  TOP_OUT = { "BOTTOM", "TOP" }, BOTTOM_OUT = { "TOP", "BOTTOM" }, LEFT_OUT = { "RIGHT", "LEFT" }, RIGHT_OUT = { "LEFT", "RIGHT" },
  INSIDE_LEFT = { "LEFT", "LEFT" }, INSIDE_RIGHT = { "RIGHT", "RIGHT" }, CENTER = { "CENTER", "CENTER" },
  TOPLEFT_OUT = { "BOTTOMLEFT", "TOPLEFT" }, TOPRIGHT_OUT = { "BOTTOMRIGHT", "TOPRIGHT" },
  BOTTOMLEFT_OUT = { "TOPLEFT", "BOTTOMLEFT" }, BOTTOMRIGHT_OUT = { "TOPRIGHT", "BOTTOMRIGHT" },
  INSIDE_TOP = { "TOP", "TOP" }, INSIDE_BOTTOM = { "BOTTOM", "BOTTOM" },
}
function U.Anchor(obj, rel, a)
  a = a or { "CENTER", 0, 0 }
  local s = SIDE[a[1]] or SIDE.CENTER
  obj:ClearAllPoints()
  obj:SetPoint(s[1], rel, s[2], a[2] or 0, a[3] or 0)
  if obj.SetJustifyH then
    local j = (s[1]:find("LEFT") and "LEFT") or (s[1]:find("RIGHT") and "RIGHT") or "CENTER"
    obj:SetJustifyH(j)
  end
end

--- Letra y tamaño de un texto: los suyos, salvo que en General haya una letra para todos.
function U.Letra(t, mas)
  local g = WP.db and WP.db.general or {}
  return (g.fuente or "") ~= "" and g.fuente or t.font or "Fonts\\ARIALN.TTF", math.max(6, ((t.size or 10) + (mas or 0)) * (g.multLetra or 1))
end
function U.Font(fs, t)
  local f, s = U.Letra(t)
  if not fs:SetFont(f, s, t.outline or "OUTLINE") then fs:SetFont("Fonts\\ARIALN.TTF", s, t.outline or "OUTLINE") end
  local c = t.color or { 1, 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, (t.outline == "" and 0.9) or 0.4)
  if t.maxWidth and t.maxWidth > 0 then fs:SetWidth(t.maxWidth) else fs:SetWidth(0) end
end

function U.ShortName(name)
  if not name then return "" end
  local db = WP.db and WP.db.general
  if not db or not db.shortNames or #name <= (db.shortNamesLen or 18) then return name end
  -- «Caballero de la Muerte de Ébano» -> «C. de la M. de Ébano»: abrevia todas las palabras menos la última
  local words = {}
  for w in name:gmatch("%S+") do words[#words + 1] = w end
  for i = 1, #words - 1 do if #words[i] > 3 then words[i] = words[i]:sub(1, 1) .. "." end end
  return table.concat(words, " ")
end

-------------------------------------------------------------------------------
-- Serializador propio
-------------------------------------------------------------------------------
local function ser(v, out)
  local t = type(v)
  if t == "nil" then out[#out + 1] = "n"
  elseif t == "boolean" then out[#out + 1] = v and "T" or "F"
  elseif t == "number" then out[#out + 1] = "N" .. tostring(v) .. ";"
  elseif t == "string" then out[#out + 1] = "S" .. #v .. ":" .. v
  elseif t == "table" then
    out[#out + 1] = "{"
    for k, x in pairs(v) do ser(k, out); ser(x, out) end
    out[#out + 1] = "}"
  end
end
function U.Serialize(v) local out = {}; ser(v, out); return table.concat(out) end

local function des(s, i)
  local c = s:sub(i, i)
  if c == "n" then return nil, i + 1
  elseif c == "T" then return true, i + 1
  elseif c == "F" then return false, i + 1
  elseif c == "N" then local j = s:find(";", i, true); return tonumber(s:sub(i + 1, j - 1)), j + 1
  elseif c == "S" then
    local j = s:find(":", i, true)
    local len = tonumber(s:sub(i + 1, j - 1))
    return s:sub(j + 1, j + len), j + len + 1
  elseif c == "{" then
    local t = {}
    i = i + 1
    while s:sub(i, i) ~= "}" do
      if i > #s then error("texto incompleto") end
      local k, v
      k, i = des(s, i)
      v, i = des(s, i)
      if k ~= nil then t[k] = v end
    end
    return t, i + 1
  end
  error("texto no válido")
end
function U.Deserialize(s) local ok, v = pcall(des, s, 1); if ok then return v end end

-- base64
local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function U.B64(data)
  return ((data:gsub(".", function(x)
    local r, b = "", x:byte()
    for i = 8, 1, -1 do r = r .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and "1" or "0") end
    return r
  end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
    if #x < 6 then return "" end
    local c = 0
    for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
    return B:sub(c + 1, c + 1)
  end) .. ({ "", "==", "=" })[#data % 3 + 1])
end
function U.UnB64(data)
  data = data:gsub("[^" .. B .. "=]", "")
  return (data:gsub(".", function(x)
    if x == "=" then return "" end
    local r, f = "", (B:find(x, 1, true) - 1)
    for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
    return r
  end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
    if #x ~= 8 then return "" end
    local c = 0
    for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
    return string.char(c)
  end))
end

--- Tabla -> texto para copiar. kind: "perfil", "script", "mod"
function U.Export(kind, t) return "!WPL1!" .. U.B64(U.Serialize({ kind = kind, data = t, v = WP.version })) end
function U.Import(text)
  text = (text or ""):gsub("%s", "")
  if text:sub(1, 6) ~= "!WPL1!" then return nil, "no es un texto de Wargames Plater" end
  local t = U.Deserialize(U.UnB64(text:sub(7)))
  if type(t) ~= "table" or not t.kind then return nil, "el texto está dañado" end
  return t.kind, t.data
end
