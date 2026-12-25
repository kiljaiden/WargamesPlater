--[[ Wargames Plater - Core/Compat.lua
     Convivencia con otros addons que también dibujan placas (ElvUI, TidyPlates, Aloft, Kui...).
     Si dos addons pintan la misma placa salen dos nombres, dos niveles y dos barras. Aquí:
       · se aparta al momento cualquier marco ajeno colgado de la placa del juego (ElvUI_NamePlateN y similares);
       · con ElvUI se ofrece apagar su módulo de placas (lo correcto: ElvUI además se lleva el icono de banda de la
         placa) y se recarga la interfaz; se pregunta una vez por personaje y se puede hacer con /wpelvui. ]]
local _, ns = ...
local WP = ns.WP

local FOREIGN = { "^ElvUI_NamePlate", "^TidyPlates", "^Aloft", "^KuiNameplate", "^ShaguPlates", "^pfNamePlate", "^NamePlatesFrame" }
local function Foreign(f)
  local n = f.GetName and f:GetName()
  if n then for _, p in ipairs(FOREIGN) do if n:find(p) then return true end end end
  return false
end

--- Aparta lo que otros addons cuelgan de la placa (se llama al dar de alta y al volver a ver cada placa)
function WP.HideForeign(uf)
  local plate = uf.plate
  if not plate then return end
  if plate.UnitFrame and plate.UnitFrame ~= uf then plate.UnitFrame:SetAlpha(0); plate.UnitFrame:Hide() end
  local kids = { plate:GetChildren() }
  for i = 1, #kids do
    local k = kids[i]
    if k ~= uf and Foreign(k) then
      k:SetAlpha(0)
      if not k.wpHidden then
        k.wpHidden = true
        k:HookScript("OnShow", function(self) if WP.plates[plate] and not WP.plates[plate].disabled then self:SetAlpha(0); self:Hide() end end)
      end
      k:Hide()
    end
  end
end

-------------------------------------------------------------------------------
-- ElvUI
-------------------------------------------------------------------------------
local function ElvNP()
  local E = ElvUI and ElvUI[1]
  if not E or not E.private or not E.private.nameplates then return end
  return E, E.private.nameplates.enable
end
function WP:ElvUIOff(ask)
  local E, on = ElvNP()
  if not E then WP:Print("ElvUI no está cargado.") return end
  if not on then WP:Print("las placas de ElvUI ya están apagadas.") return end
  local function doit() E.private.nameplates.enable = false; ReloadUI() end
  if not ask then doit() return end
  StaticPopupDialogs.WARGAMESPLATER_ELVUI = StaticPopupDialogs.WARGAMESPLATER_ELVUI or {
    text = "|cff40dcc8Wargames Plater|r\n\nElvUI también está dibujando las placas: por eso salen los nombres duplicados.\n¿Apago las placas de ElvUI y recargo la interfaz?\n\n(El resto de ElvUI sigue igual. Se pueden volver a encender en sus opciones.)",
    button1 = "Sí, apagar y recargar", button2 = "Más tarde",
    OnAccept = function() doit() end,
    OnCancel = function() WP.askedElv = true end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("WARGAMESPLATER_ELVUI")
end
WP:On("PLAYER_ENTERING_WORLD", function()
  WP:After(4, function()
    local E, on = ElvNP()
    if not (E and on) or WP.askedElv then return end
    WP.askedElv = true
    if not InCombatLockdown() then WP:ElvUIOff(true) end
  end)
end)
SLASH_WARGAMESPLATERELV1 = "/wpelvui"
SlashCmdList.WARGAMESPLATERELV = function() WP:ElvUIOff(true) end
