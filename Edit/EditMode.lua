local _, ns = ...
local L = ns.L

-- ==========================================
-- MODO EDICION
-- ==========================================
-- Vista propia (no la de Blizzard) que solo toca nuestros marcos. Rejilla con iman;
-- se arrastra el marco con el raton o se mueve pixel a pixel con las flechas
-- (Mayus = 10 px). Clic en una parte la selecciona: alrededor salen los "+" de sus
-- zonas para colgar componentes nuevos, la X la borra y la rueda cambia su tamano.
-- Clic derecho en el marco: material, plantilla y tipo de retrato.
-- Solo fuera de combate: al entrar en combate se cierra solo.

local E = { active = false }
ns.EditMode = E
local sel = { unit = "player", id = "core" }
local GRIDS = { 8, 16, 32 }

local function Def(unit) return ns.db.frames[unit or sel.unit] end
local function Uf(unit) return ns.frames[unit or sel.unit] end

-- ---------- Rejilla ----------
local grid = CreateFrame("Frame", nil, UIParent)
grid:SetAllPoints()
grid:SetFrameStrata("BACKGROUND")
grid:Hide()
grid.lines = {}

local function DrawGrid()
    for _, l in ipairs(grid.lines) do l:Hide() end
    local step, w, h, n = ns.db.grid, UIParent:GetWidth(), UIParent:GetHeight(), 0
    local function Line(vertical, off)
        n = n + 1
        local l = grid.lines[n] or grid:CreateTexture(nil, "BACKGROUND")
        grid.lines[n] = l
        local center = off == 0
        l:SetColorTexture(center and 1 or 1, center and 0.3 or 1, center and 0.3 or 1, center and 0.5 or 0.12)
        l:ClearAllPoints()
        if vertical then
            l:SetSize(1, h); l:SetPoint("CENTER", grid, "CENTER", off, 0)
        else
            l:SetSize(w, 1); l:SetPoint("CENTER", grid, "CENTER", 0, off)
        end
        l:Show()
    end
    for x = 0, w / 2, step do Line(true, x); if x > 0 then Line(true, -x) end end
    for y = 0, h / 2, step do Line(false, y); if y > 0 then Line(false, -y) end end
end

-- ---------- Menu emergente propio (no depende de UIDropDownMenu) ----------
local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
menu:SetFrameStrata("FULLSCREEN_DIALOG")
menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
menu:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
menu:SetBackdropBorderColor(0.5, 0.4, 0.7, 1)
menu:EnableMouse(true)
menu:Hide()
menu.rows = {}

-- items: { text, func, checked, header }
local function OpenMenu(anchor, items)
    for _, r in ipairs(menu.rows) do r:Hide() end
    local width = 140
    for i, it in ipairs(items) do
        local r = menu.rows[i]
        if not r then
            r = CreateFrame("Button", nil, menu)
            r:SetHeight(18)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", 8, 0)
            r:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
            r:GetHighlightTexture():SetVertexColor(0.5, 0.4, 0.7, 0.35)
            menu.rows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
        r:SetPoint("RIGHT", -4, 0)
        r.text:SetText((it.header and "|cffC47FF3" or "") .. (it.checked and "> " or "") .. it.text)
        r:SetEnabled(not it.header)
        r:SetScript("OnClick", function() menu:Hide(); it.func() end)
        r:Show()
        width = math.max(width, r.text:GetStringWidth() + 24)
    end
    menu:SetSize(width, #items * 18 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMRIGHT", 2, -2)
    menu:Show()
end

-- ---------- Cambios en la definicion ----------
local function Changed()
    ns.Rebuild(sel.unit)
end

local function AddComponent(zone, ctype)
    local def = Def()
    local id = ns.NewNodeId(def.nodes)
    local c = ns.COMPONENTS[ctype]
    def.nodes[id] = { type = ctype, parent = sel.id, zone = zone,
        size = zone == "inside" and c.inside or c.outside, order = ns.NextOrder(def.nodes, sel.id, zone) }
    sel.id = id
    Changed()
end

local function Resize(delta)
    local def = Def()
    if sel.id == "core" then
        if IsShiftKeyDown() then def.h = math.max(16, def.h + delta * 2) else def.w = math.max(40, def.w + delta * 4) end
    else
        local n = def.nodes[sel.id]
        if n.zone == "inside" then n.size = math.max(1, (n.size or 1) + delta)
        else n.size = math.max(6, (n.size or 16) + delta * 2) end
    end
    Changed()
end

local function Nudge(dx, dy)
    local def = Def()
    def.x, def.y = def.x + dx, def.y + dy
    Changed()
end

local function FrameMenu(anchor)
    local def, items = Def(), { { text = L.MATERIAL, header = true } }
    for _, m in ipairs(ns.MATERIAL_ORDER) do
        items[#items + 1] = { text = L["MATERIAL_" .. m:upper()], checked = def.material == m,
            func = function() def.material = m; Changed() end }
    end
    items[#items + 1] = { text = L.PORTRAIT, header = true }
    for _, p in ipairs({ "2D", "3D" }) do
        items[#items + 1] = { text = L["PORTRAIT_" .. p], checked = def.portrait == p,
            func = function() def.portrait = p; Changed() end }
    end
    items[#items + 1] = { text = L.TEMPLATE, header = true }
    for _, t in ipairs(ns.TEMPLATE_ORDER) do
        items[#items + 1] = { text = L["TEMPLATE_" .. t:upper()], checked = def.template == t, func = function()
            local new = ns.NewFrameDef(sel.unit, t)
            new.x, new.y = def.x, def.y
            ns.db.frames[sel.unit] = new
            sel.id = "core"
            Changed()
        end }
    end
    OpenMenu(anchor, items)
end

-- ---------- Capa de edicion por marco ----------
local layers = {}

local function Outline(f, r, g, b, a)
    f.outline = f.outline or {}
    for i = 1, 4 do
        local t = f.outline[i] or f:CreateTexture(nil, "OVERLAY")
        f.outline[i] = t
        t:SetColorTexture(r, g, b, a)
        t:ClearAllPoints()
    end
    local o = f.outline
    o[1]:SetPoint("TOPLEFT"); o[1]:SetPoint("TOPRIGHT"); o[1]:SetHeight(1)
    o[2]:SetPoint("BOTTOMLEFT"); o[2]:SetPoint("BOTTOMRIGHT"); o[2]:SetHeight(1)
    o[3]:SetPoint("TOPLEFT"); o[3]:SetPoint("BOTTOMLEFT"); o[3]:SetWidth(1)
    o[4]:SetPoint("TOPRIGHT"); o[4]:SetPoint("BOTTOMRIGHT"); o[4]:SetWidth(1)
end

local function NewHit(layer)
    local b = CreateFrame("Button", nil, layer)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetAllPoints()
    Outline(b, 1, 1, 1, 0.35)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(self, d)
        if sel.unit == layer.unit and sel.id == self.id then Resize(d) end
    end)
    return b
end

local function SmallButton(parent, text)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(18, 18)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropBorderColor(1, 1, 1, 0.8)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER", 0, 1)
    b.text:SetText(text)
    return b
end

local function Layer(unit)
    if layers[unit] then return layers[unit] end
    local layer = CreateFrame("Frame", nil, UIParent)
    layer.unit, layer.hits = unit, {}
    layer:SetFrameStrata("DIALOG")
    layer:EnableKeyboard(true)
    layer:SetScript("OnKeyDown", function(self, key)
        local step = IsShiftKeyDown() and 10 or 1
        local moves = { UP = { 0, step }, DOWN = { 0, -step }, LEFT = { -step, 0 }, RIGHT = { step, 0 } }
        local mv = sel.unit == unit and moves[key]
        self:SetPropagateKeyboardInput(not mv)
        if mv then Nudge(mv[1], mv[2]) end
    end)
    layer.label = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    layer.label:SetPoint("BOTTOMLEFT", layer, "TOPLEFT", 0, 4)
    layer.label:SetText(L["UNIT_" .. unit:upper()])

    -- arrastrar el marco entero desde cualquier parte
    layer.drag = function(hit)
        hit:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" then return end
            local s = UIParent:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            local def = Def(unit)
            layer.start = { cx / s, cy / s, def.x, def.y, moved = false }
            layer:SetScript("OnUpdate", function()
                local x, y = GetCursorPosition()
                local st = layer.start
                local nx, ny = st[3] + x / s - st[1], st[4] + y / s - st[2]
                if math.abs(nx - st[3]) + math.abs(ny - st[4]) > 2 then st.moved = true end
                if st.moved then
                    Uf(unit):ClearAllPoints()
                    Uf(unit):SetPoint("CENTER", UIParent, "CENTER", nx, ny)
                    st.nx, st.ny = nx, ny
                end
            end)
        end)
        hit:SetScript("OnMouseUp", function()
            layer:SetScript("OnUpdate", nil)
            local st = layer.start
            if st and st.moved then
                local g, def = ns.db.grid, Def(unit)
                def.x, def.y = math.floor(st.nx / g + 0.5) * g, math.floor(st.ny / g + 0.5) * g
                sel.unit = unit
                ns.Rebuild(unit)
            end
            layer.start = nil
        end)
    end

    layer.plus = {}
    for _, zone in ipairs(ns.ZONES) do
        local b = SmallButton(layer, "+")
        b:SetBackdropColor(0.8, 0.1, 0.1, 0.95)
        b:SetScript("OnClick", function(self)
            local items = { { text = L.ADD_COMPONENT, header = true } }
            for _, t in ipairs(ns.COMPONENT_ORDER) do
                items[#items + 1] = { text = L["COMP_" .. t:upper()], func = function() AddComponent(zone, t) end }
            end
            OpenMenu(self, items)
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["ZONE_" .. zone:upper()])
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        layer.plus[zone] = b
    end
    layer.del = SmallButton(layer, "x")
    layer.del:SetBackdropColor(0.15, 0.15, 0.15, 0.95)
    layer.del:SetScript("OnClick", function()
        ns.RemoveNode(Def(unit).nodes, sel.id)
        sel.id = "core"
        Changed()
    end)
    layers[unit] = layer
    return layer
end

local function RefreshLayer(unit)
    local layer, uf, def = Layer(unit), Uf(unit), Def(unit)
    layer:ClearAllPoints()
    layer:SetAllPoints(uf)
    for _, h in pairs(layer.hits) do h:Hide() end
    local function Hit(id, r)
        local h = layer.hits[id] or NewHit(layer)
        layer.hits[id] = h
        h.id = id
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", layer, "TOPLEFT", r.x, -r.y)
        h:SetSize(r.w, r.h)
        h:SetFrameLevel(layer:GetFrameLevel() + (id == "core" and 1 or 3))
        local on = sel.unit == unit and sel.id == id
        h.fill:SetColorTexture(0.6, 0.4, 1, on and 0.25 or 0.05)
        Outline(h, on and 0.8 or 1, on and 0.6 or 1, 1, on and 1 or 0.3)
        h:SetScript("OnClick", function(self, button)
            sel.unit, sel.id = unit, id
            if button == "RightButton" then FrameMenu(self) else E.Refresh() end
        end)
        layer.drag(h)
        h:Show()
    end
    Hit("core", uf.rects.core)
    for id in pairs(def.nodes) do Hit(id, uf.rects[id]) end

    -- "+" y X alrededor de lo seleccionado
    for _, b in pairs(layer.plus) do b:Hide() end
    layer.del:Hide()
    if sel.unit ~= unit then return end
    local target = layer.hits[sel.id]
    if not target then sel.id = "core"; target = layer.hits.core end
    local p = layer.plus
    p.top:SetPoint("BOTTOM", target, "TOP", 0, 3)
    p.bottom:SetPoint("TOP", target, "BOTTOM", 0, -3)
    p.left:SetPoint("RIGHT", target, "LEFT", -3, 0)
    p.right:SetPoint("LEFT", target, "RIGHT", 3, 0)
    p.inside:SetPoint("CENTER", target, "CENTER")
    for zone, b in pairs(p) do
        b:SetFrameLevel(layer:GetFrameLevel() + 10)
        b:SetShown(zone ~= "inside" or sel.id == "core")
    end
    if sel.id ~= "core" then
        layer.del:SetPoint("BOTTOMLEFT", target, "TOPRIGHT", -6, -6)
        layer.del:SetFrameLevel(layer:GetFrameLevel() + 10)
        layer.del:Show()
    end
end

-- ---------- Barra de herramientas ----------
local bar = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
bar:SetSize(420, 52)
bar:SetPoint("TOP", 0, -40)
bar:SetFrameStrata("FULLSCREEN_DIALOG")
bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
bar:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
bar:SetBackdropBorderColor(0.5, 0.4, 0.7, 1)
bar:Hide()

local function ToolButton(text, x, onClick)
    local b = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    b:SetSize(110, 22)
    b:SetPoint("TOPLEFT", x, -6)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

bar.help = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.help:SetPoint("BOTTOM", 0, 6)
ToolButton(L.DONE, 10, function() E.Stop() end)
bar.gridBtn = ToolButton("", 155, function(self)
    local i = tIndexOf(GRIDS, ns.db.grid) or 1
    ns.db.grid = GRIDS[i % #GRIDS + 1]
    self:SetText(L.GRID:format(ns.db.grid))
    DrawGrid()
end)
ToolButton(L.RESET_FRAME, 300, function()
    ns.db.frames[sel.unit] = ns.NewFrameDef(sel.unit, Def().template)
    sel.id = "core"
    Changed()
end)

-- ---------- Entrar / salir ----------
function E.Refresh()
    for _, unit in ipairs(ns.UNITS) do
        RefreshLayer(unit)
        layers[unit]:Show()
    end
end

function E.Start()
    if InCombatLockdown() then print("|cffd597ffForever Unit Frames|r: " .. L.NO_COMBAT) return end
    E.active = true
    for _, unit in ipairs(ns.UNITS) do
        local uf = Uf(unit)
        if unit == "target" then UnregisterUnitWatch(uf) end
        uf:Show()
    end
    DrawGrid()
    grid:Show()
    bar.gridBtn:SetText(L.GRID:format(ns.db.grid))
    bar.help:SetText(L.EDIT_HELP)
    bar:Show()
    E.Refresh()
end

function E.Stop()
    E.active = false
    grid:Hide(); bar:Hide(); menu:Hide()
    for _, l in pairs(layers) do l:Hide() end
    local t = Uf("target")
    if not t then return end
    if InCombatLockdown() then E.needWatch = true else RegisterUnitWatch(t) end
end

function E.Toggle()
    if E.active then E.Stop() else E.Start() end
end
