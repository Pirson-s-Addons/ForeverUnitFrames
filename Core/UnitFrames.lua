local _, ns = ...

-- ==========================================
-- MARCOS DE UNIDAD
-- ==========================================
-- Un boton seguro por unidad (clic izquierdo selecciona, derecho abre el menu de la
-- unidad). Los componentes cuelgan de el; tamanos y posiciones solo cambian fuera de
-- combate (Rebuild), los valores en cualquier momento (Update).

ns.frames = {}

local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
    "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }

local hidden = CreateFrame("Frame")
hidden:Hide()

local function HideBlizzard(f)
    if not f then return end
    f:UnregisterAllEvents()
    f:Hide()
    f:SetParent(hidden)
end

local function UpdateAll(uf)
    if not UnitExists(uf.unit) then return end
    for _, o in pairs(uf.comps) do
        if o.active then ns.TYPES[o.type].Update(o, uf.unit) end
    end
end
ns.UpdateFrame = UpdateAll

function ns.Rebuild(unit)
    if InCombatLockdown() then ns.pendingRebuild = true return end
    local uf, def = ns.frames[unit], ns.db.frames[unit]
    uf:ClearAllPoints()
    uf:SetPoint("CENTER", UIParent, "CENTER", def.x, def.y)
    uf:SetSize(def.w, def.h)
    ns.SkinBox(uf.core, def.material, def.w, def.h)
    uf.dragon:SetShown(ns.MATERIALS[def.material].dragon == true)
    uf.dragon:SetSize(def.h * 1.5, def.h * 1.5)

    local rects = ns.Layout(def)
    uf.rects = rects
    for _, o in pairs(uf.comps) do o.active = false; o.frame:Hide() end
    local minX, minY, maxX, maxY = 0, 0, def.w, def.h
    for id, node in pairs(def.nodes) do
        local o = uf.comps[id]
        if not o or o.type ~= node.type then
            if o then o.frame:Hide() end
            o = ns.TYPES[node.type].New(uf)
            o.type = node.type
            uf.comps[id] = o
        end
        local r = rects[id]
        o.frame:ClearAllPoints()
        o.frame:SetPoint("TOPLEFT", uf, "TOPLEFT", r.x, -r.y)
        o.frame:SetSize(r.w, r.h)
        o.frame:SetFrameLevel(uf:GetFrameLevel() + (node.zone == "inside" and 2 or 1))
        ns.TYPES[node.type].Apply(o, r, def, node)
        o.active = true
        o.frame:Show()
        minX, minY = math.min(minX, r.x), math.min(minY, r.y)
        maxX, maxY = math.max(maxX, r.x + r.w), math.max(maxY, r.y + r.h)
    end
    -- el clic vale en todo lo que cuelga del marco, no solo en el nucleo
    uf:SetHitRectInsets(minX, def.w - maxX, minY, def.h - maxY)
    UpdateAll(uf)
    if ns.EditMode and ns.EditMode.active then ns.EditMode.Refresh() end
end

function ns.RebuildAll()
    ns.pendingRebuild = false
    for _, unit in ipairs(ns.UNITS) do ns.Rebuild(unit) end
end

local function Create(unit)
    local uf = CreateFrame("Button", "ForeverUnitFrames_" .. unit, UIParent, "SecureUnitButtonTemplate")
    uf.unit, uf.comps = unit, {}
    uf:SetAttribute("unit", unit)
    uf:SetAttribute("type1", "target")
    uf:SetAttribute("type2", "togglemenu")
    uf:RegisterForClicks("AnyUp")
    uf:SetFrameStrata("LOW")
    uf.core = ns.Box(uf)
    uf.core:SetAllPoints()
    uf.deco = CreateFrame("Frame", nil, uf)
    uf.deco:SetAllPoints()
    uf.deco:SetFrameLevel(uf:GetFrameLevel() + 20)
    uf.dragon = uf.deco:CreateTexture(nil, "OVERLAY")
    uf.dragon:SetTexture("Interface\\AddOns\\ForeverUnitFrames\\media\\elite\\dragon")
    uf.dragon:SetPoint("CENTER", uf, "TOPLEFT", 4, -4)
    for _, e in ipairs(UNIT_EVENTS) do uf:RegisterUnitEvent(e, unit) end
    uf:SetScript("OnEvent", UpdateAll)
    uf:SetScript("OnShow", UpdateAll)
    uf:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then
        uf:RegisterEvent("PLAYER_TARGET_CHANGED")
        RegisterUnitWatch(uf)
    end
    ns.frames[unit] = uf
    return uf
end

function ns.CreateUnitFrames()
    for _, unit in ipairs(ns.UNITS) do Create(unit) end
    if ns.db.hideBlizzard then
        HideBlizzard(PlayerFrame)
        HideBlizzard(TargetFrame)
    end
    ns.RebuildAll()
end
