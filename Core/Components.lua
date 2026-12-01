local _, ns = ...

-- ==========================================
-- MATERIALES Y COMPONENTES
-- ==========================================
-- Cada componente es un objeto { frame, Apply(rect, def, node), Update(unit) }. Apply
-- solo se llama fuera de combate (cambia tamanos); Update en cada evento de la unidad.
-- Los valores de vida y poder son secretos en combate: solo pasan por SetValue,
-- SetMinMaxValues y SetFormattedText, que los aceptan desde un addon. Nada de cuentas.

local MEDIA = "Interface\\AddOns\\ForeverUnitFrames\\media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local FONT = "GameFontHighlight"
-- hueco real del aro (meta.json): el retrato se escala a el
local HOLE = { metal = 0.719, elite = 0.559, piedra = 0.516, bosque = 0.539, lava = 0.672 }
-- ranuras de barra: parte util dentro de la textura de 512x128 (meta.json "content")
local SLOT = { metal = { 42, 0, 427, 128 }, elite = { 0, 8, 512, 111 }, piedra = { 66, 0, 380, 128 },
    bosque = { 0, 8, 512, 111 }, lava = { 45, 0, 422, 128 } }
local CAP = 0.12 -- cada tapa de la ranura: 12% del ancho util

-- ---------- Caja: fondo + borde del material ----------
local function Box(parent)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    box.edge = CreateFrame("Frame", nil, box)
    box.edge:SetFrameLevel(box:GetFrameLevel() + 5)
    box.border = box.edge:CreateTexture(nil, "OVERLAY")
    box.border:SetAllPoints()
    return box
end

local function SkinBox(box, material, w, h)
    local m = ns.MATERIALS[material]
    box.bg:SetColorTexture(0.03, 0.03, 0.04, 0.85)
    if not m.corner then
        box:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
        box:SetBackdropBorderColor(0.25, 0.25, 0.28, 1)
        box.edge:Hide()
        return
    end
    box:SetBackdrop(nil)
    -- la esquina mide m.corner px en la textura: se encoge el marco del borde para que en
    -- pantalla ocupe ~40% del lado corto (entre 10 y 28 px)
    local corner = math.max(10, math.min(28, math.min(w, h) * 0.4))
    local scale = corner / m.corner
    local out = corner * 0.18
    box.edge:SetScale(scale)
    box.edge:ClearAllPoints()
    box.edge:SetPoint("CENTER", box, "CENTER", 0, 0)
    box.edge:SetSize((w + 2 * out) / scale, (h + 2 * out) / scale)
    box.border:SetTexture(MEDIA .. material .. "\\borde")
    box.border:SetTextureSliceMargins(m.corner, m.corner, m.corner, m.corner)
    box.edge:Show()
end
ns.Box, ns.SkinBox = Box, SkinBox

-- ---------- Barra (vida / poder) ----------
local function NewBar(parent)
    local o = { frame = CreateFrame("Frame", nil, parent) }
    local f = o.frame
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.bar = CreateFrame("StatusBar", nil, f)
    f.caps = {}
    for i = 1, 3 do f.caps[i] = f:CreateTexture(nil, "OVERLAY") end
    f.text = f.bar:CreateFontString(nil, "OVERLAY", FONT)
    f.text:SetPoint("CENTER")
    f.flat = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.flat:SetAllPoints()
    return o
end

local function ApplyBar(o, rect, def)
    local f, mat, slot = o.frame, def.material, SLOT[def.material]
    local vertical = rect.orient == "VERTICAL"
    f.bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
    f.bar:SetRotatesTexture(vertical)
    f.text:SetShown(not vertical)
    f.back:SetColorTexture(0, 0, 0, 0.8)
    f.bar:ClearAllPoints()
    f.back:ClearAllPoints()
    if not slot or vertical then
        -- plano (o vertical, que aun no tiene ranura girada): fondo negro y filo de 1 px
        for _, c in ipairs(f.caps) do c:Hide() end
        f.flat:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
        f.flat:SetBackdropBorderColor(0, 0, 0, 1)
        f.flat:Show()
        f.bar:SetPoint("TOPLEFT", 1, -1)
        f.bar:SetPoint("BOTTOMRIGHT", -1, 1)
        f.bar:SetStatusBarTexture(slot and (MEDIA .. mat .. "\\barra_relleno") or WHITE)
    else
        -- ranura del material en 3 trozos (tapa, centro estirado, tapa) para no deformarla
        f.flat:Hide()
        local x0, y0, cw, ch = slot[1] / 512, slot[2] / 128, slot[3] / 512, slot[4] / 128
        local capTex = cw * CAP
        local capW = rect.h * (slot[3] * CAP) / slot[4]
        local l, m, r = f.caps[1], f.caps[2], f.caps[3]
        for _, c in ipairs(f.caps) do c:SetTexture(MEDIA .. mat .. "\\barra_ranura"); c:ClearAllPoints(); c:Show() end
        l:SetTexCoord(x0, x0 + capTex, y0, y0 + ch)
        l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(capW)
        r:SetTexCoord(x0 + cw - capTex, x0 + cw, y0, y0 + ch)
        r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(capW)
        m:SetTexCoord(x0 + capTex, x0 + cw - capTex, y0, y0 + ch)
        m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
        local ix, iy = capW * 0.6, rect.h * 0.22
        f.bar:SetPoint("TOPLEFT", ix, -iy)
        f.bar:SetPoint("BOTTOMRIGHT", -ix, iy)
        f.bar:SetStatusBarTexture(MEDIA .. mat .. "\\barra_relleno")
    end
    f.back:SetAllPoints(f.bar)
    f.bar:GetStatusBarTexture():SetDesaturated(true)
end

local SMOOTH = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut

local function SetBar(f, cur, max)
    f.bar:SetMinMaxValues(0, max)
    f.bar:SetValue(cur, SMOOTH)
    f.text:SetFormattedText("%s / %s", cur, max)
end

local function UnitColor(unit)
    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        local c = class and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
    end
    local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[UnitReaction(unit, "player") or 4]
    if c then return c.r, c.g, c.b end
    return 0.2, 0.8, 0.2
end

local TYPES = {}

TYPES.health = {
    New = NewBar,
    Apply = ApplyBar,
    Update = function(o, unit)
        local f = o.frame
        f.bar:SetStatusBarColor(UnitColor(unit))
        SetBar(f, UnitHealth(unit), UnitHealthMax(unit))
    end,
}

TYPES.power = {
    New = NewBar,
    Apply = ApplyBar,
    Update = function(o, unit)
        local f = o.frame
        local _, token = UnitPowerType(unit)
        local c = PowerBarColor and (PowerBarColor[token] or PowerBarColor.MANA) or { r = 0, g = 0.4, b = 1 }
        f.bar:SetStatusBarColor(c.r, c.g, c.b)
        SetBar(f, UnitPower(unit), UnitPowerMax(unit))
    end,
}

-- ---------- Retrato ----------
TYPES.portrait = {
    New = function(parent)
        local o = { frame = CreateFrame("Frame", nil, parent) }
        local f = o.frame
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.mask = f:CreateMaskTexture()
        f.mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        f.model = CreateFrame("PlayerModel", nil, f)
        f.ring = f:CreateTexture(nil, "OVERLAY")
        f.box = Box(f)
        return o
    end,
    Apply = function(o, rect, def)
        local f, mat = o.frame, def.material
        o.is3D = def.portrait == "3D"
        local s = math.min(rect.w, rect.h)
        f.tex:ClearAllPoints(); f.tex:SetPoint("CENTER"); f.tex:SetSize(s, s)
        f.mask:ClearAllPoints(); f.mask:SetAllPoints(f.tex)
        f.model:ClearAllPoints(); f.model:SetPoint("CENTER"); f.model:SetSize(s - 2, s - 2)
        f.tex:SetShown(not o.is3D)
        f.model:SetShown(o.is3D)
        if o.is3D then
            -- 3D: cuadrado dentro de una caja del material (los modelos no admiten mascara)
            f.ring:Hide()
            f.box:ClearAllPoints(); f.box:SetAllPoints(f.model)
            f.box:SetFrameLevel(f.model:GetFrameLevel() + 1)
            f.box.bg:Hide()
            SkinBox(f.box, mat, s, s)
            f.box:Show()
        else
            f.box:Hide()
            f.tex:AddMaskTexture(f.mask)
            if HOLE[mat] then
                -- el aro se agranda para que su hueco coincida con el retrato
                local r = s / HOLE[mat]
                f.ring:SetTexture(MEDIA .. mat .. "\\aro_retrato")
                f.ring:ClearAllPoints(); f.ring:SetPoint("CENTER"); f.ring:SetSize(r, r)
                f.ring:Show()
            else
                f.ring:Hide()
            end
        end
    end,
    Update = function(o, unit)
        if o.is3D then
            o.frame.model:SetUnit(unit)
            o.frame.model:SetPortraitZoom(1)
        else
            SetPortraitTexture(o.frame.tex, unit)
        end
    end,
}

-- ---------- Nombre ----------
TYPES.name = {
    New = function(parent)
        local o = { frame = CreateFrame("Frame", nil, parent) }
        o.frame.box = Box(o.frame)
        o.frame.box:SetAllPoints()
        o.frame.text = o.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        o.frame.text:SetPoint("LEFT", 4, 0)
        o.frame.text:SetPoint("RIGHT", -4, 0)
        return o
    end,
    Apply = function(o, rect, def, node)
        local inside = node.zone == "inside"
        o.frame.box:SetShown(not inside)
        if not inside then SkinBox(o.frame.box, def.material, rect.w, rect.h) end
        o.frame.text:SetJustifyH(inside and "LEFT" or "CENTER")
    end,
    Update = function(o, unit) o.frame.text:SetText(UnitName(unit) or "") end,
}

-- ---------- Nivel ----------
TYPES.level = {
    New = function(parent)
        local o = { frame = CreateFrame("Frame", nil, parent) }
        local f = o.frame
        f.box = Box(f)
        f.medal = f:CreateTexture(nil, "ARTWORK")
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.text:SetPoint("CENTER")
        return o
    end,
    Apply = function(o, rect, def)
        local f, m = o.frame, ns.MATERIALS[def.material]
        local s = math.min(rect.w, rect.h)
        f.medal:ClearAllPoints(); f.medal:SetPoint("CENTER"); f.medal:SetSize(s * 1.25, s * 1.25)
        f.box:ClearAllPoints(); f.box:SetPoint("CENTER"); f.box:SetSize(s, s)
        if m.medal then
            f.medal:SetTexture(MEDIA .. m.medal .. "\\medalla_nivel")
            f.medal:Show(); f.box:Hide()
        else
            f.medal:Hide(); f.box:Show()
            SkinBox(f.box, def.material, s, s)
        end
    end,
    Update = function(o, unit)
        local lvl = UnitLevel(unit)
        if issecretvalue and issecretvalue(lvl) then o.frame.text:SetText(lvl) return end
        o.frame.text:SetText((lvl and lvl > 0) and lvl or "??")
    end,
}

ns.TYPES = TYPES
