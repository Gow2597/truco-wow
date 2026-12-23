-- Piezas de ventana que comparten el Truco y el póker.
local T = Truco
local W = {}
T.Widgets = W

W.WHITE = "Interface\\Buttons\\WHITE8X8"
W.TEX = "Interface\\AddOns\\Truco\\Textures\\"
W.PANEL_WIDTH = 200

function W.HideTooltip()
    GameTooltip:Hide()
end

function W.ShowTooltip(owner, msg)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(msg)
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Cartas
---------------------------------------------------------------------------
-- folder: subcarpeta de las caras, con la barra final ("" = la del Truco).
function W.Card(parent, w, h, folder)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w)
    b:SetHeight(h)
    b.folder = folder or ""
    -- Resplandor detrás de la carta cuando se puede jugar.
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(W.TEX .. "Brillo")
    b.glow:SetBlendMode("ADD")
    b.glow:SetPoint("TOPLEFT", -7, 8)
    b.glow:SetPoint("BOTTOMRIGHT", 7, -8)
    b.glow:Hide()
    b.slot = b:CreateTexture(nil, "BORDER")
    b.slot:SetTexture(W.WHITE)
    b.slot:SetVertexColor(0, 0, 0, 0.3)
    b.slot:SetAllPoints(b)
    b.art = b:CreateTexture(nil, "ARTWORK")
    b.art:SetAllPoints(b)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    return b
end

-- mode: "face" | "back" | "empty"
function W.SetCard(b, id, mode)
    b.id = id
    if mode == "empty" then
        b.art:Hide()
        b.slot:Show()
    else
        b.art:SetTexture(W.TEX .. (mode == "back" and "Dorso" or b.folder .. id))
        b.art:Show()
        b.slot:Hide()
    end
end

-- Muestra el nombre de la carta al pasar el mouse.
function W.CardTooltip(b, nameOf)
    b:SetScript("OnEnter", function()
        if b.id and b.id ~= "" then W.ShowTooltip(b, nameOf(b.id)) end
    end)
    b:SetScript("OnLeave", W.HideTooltip)
end

---------------------------------------------------------------------------
-- Textos, botones y ventana
---------------------------------------------------------------------------
function W.Text(parent, template, x, y, anchor)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    fs:SetPoint(anchor or "TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    return fs
end

function W.Button(parent, name, w, h, x, y, label, onClick)
    local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    b:SetWidth(w)
    b:SetHeight(h)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

-- Ventana principal. posKey: dónde se guarda su posición en TrucoDB.
function W.Window(name, posKey, title)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetWidth(640)
    f:SetHeight(506)
    f:SetPoint("CENTER", W.PANEL_WIDTH / 2, 0)
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetClampRectInsets(8 - W.PANEL_WIDTH, 0, 0, 0) -- cuenta también el panel izquierdo
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        if TrucoDB then TrucoDB[posKey] = { point, relPoint, x, y } end
    end)
    tinsert(UISpecialFrames, name)
    f:Hide()

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    f.title = W.Text(f, "GameFontNormalLarge", 0, -18, "TOP")
    f.title:ClearAllPoints()
    f.title:SetPoint("TOP", f, "TOP", 0, -18)
    f.title:SetText(title)
    return f
end

function W.RestorePosition(f, posKey)
    local p = TrucoDB and TrucoDB[posKey]
    if not f or not p then return end
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- Panel pegado a la izquierda de la ventana. Arrastrarlo la mueve entera.
function W.SidePanel(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetWidth(W.PANEL_WIDTH)
    p:SetHeight(f:GetHeight())
    p:SetPoint("TOPRIGHT", f, "TOPLEFT", 8, 0)
    p:SetBackdrop(f:GetBackdrop())
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
    p:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
    return p
end

-- Paño verde de la mesa.
function W.Felt(f, y, h)
    local felt = f:CreateTexture(nil, "BORDER")
    felt:SetTexture(W.WHITE)
    felt:SetVertexColor(0.05, 0.35, 0.15, 0.85)
    felt:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
    felt:SetWidth(392)
    felt:SetHeight(h)
end

-- Registro de la partida, con la rueda del mouse para desplazarse.
function W.Log(f, y, h)
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 420, y)
    box:SetWidth(200)
    box:SetHeight(h)
    box:SetBackdrop({
        bgFile = W.WHITE,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    box:SetBackdropColor(0, 0, 0, 0.6)
    box:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    local log = CreateFrame("ScrollingMessageFrame", nil, box)
    log:SetPoint("TOPLEFT", 8, -8)
    log:SetPoint("BOTTOMRIGHT", -8, 8)
    log:SetFontObject(GameFontHighlightSmall)
    log:SetJustifyH("LEFT")
    log:SetMaxLines(300)
    log:SetFading(false)
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(frame, delta)
        if delta > 0 then frame:ScrollUp() else frame:ScrollDown() end
    end)
    return log
end
