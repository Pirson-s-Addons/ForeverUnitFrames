local ADDON_NAME, ns = ...
ns.L = ns.L or {}

-- ==========================================
-- DATOS: COMPONENTES, MATERIALES Y PLANTILLAS
-- ==========================================

ns.UNITS = { "player", "target" }

-- size: peso dentro del nucleo, o grosor en pixeles fuera de el
ns.COMPONENTS = {
    portrait = { inside = 1, outside = 56 },
    name     = { inside = 1, outside = 18 },
    level    = { inside = 1, outside = 26 },
    health   = { inside = 2, outside = 18 },
    power    = { inside = 1, outside = 12 },
}
ns.COMPONENT_ORDER = { "portrait", "name", "level", "health", "power" }

-- corner: esquina del borde en pixeles de la textura de 512 (medido a ojo en cada imagen)
ns.MATERIALS = {
    plano  = {},
    metal  = { corner = 110, medal = "metal" },
    elite  = { corner = 120, medal = "metal", dragon = true },
    piedra = { corner = 110, medal = "piedra" },
    bosque = { corner = 120, medal = "bosque" },
    lava   = { corner = 115, medal = "lava" },
}
ns.MATERIAL_ORDER = { "plano", "metal", "elite", "piedra", "bosque", "lava" }

local function N(type, parent, zone, size, order)
    return { type = type, parent = parent, zone = zone, size = size, order = order }
end

ns.TEMPLATES = {
    moderno = function() return { material = "plano", w = 220, h = 40, portrait = "2D", nodes = {
        ["1"] = N("health", "core", "inside", 3, 1), ["2"] = N("power", "core", "inside", 1, 2),
        ["3"] = N("name", "core", "top", 16, 1) } } end,
    clasico = function() return { material = "metal", w = 240, h = 76, portrait = "2D", nodes = {
        ["1"] = N("portrait", "core", "inside", 1, 1), ["2"] = N("name", "core", "inside", 1, 2),
        ["3"] = N("health", "core", "inside", 2, 3), ["4"] = N("power", "core", "inside", 1, 4),
        ["5"] = N("level", "1", "bottom", 22, 1) } } end,
    retro = function() return { material = "plano", w = 240, h = 52, portrait = "3D", nodes = {
        ["1"] = N("health", "core", "inside", 3, 1), ["2"] = N("power", "core", "inside", 2, 2),
        ["3"] = N("name", "core", "top", 26, 1), ["4"] = N("level", "core", "right", 30, 1),
        ["5"] = N("portrait", "core", "left", 82, 1) } } end,
    tematico = function() local t = ns.TEMPLATES.clasico(); t.material = "piedra"; return t end,
}
ns.TEMPLATE_ORDER = { "moderno", "clasico", "retro", "tematico" }

ns.DEFAULT_POS = { player = { -280, -160 }, target = { 280, -160 } }

function ns.NewFrameDef(unit, template)
    local def = ns.TEMPLATES[template or "clasico"]()
    def.unit, def.template = unit, template or "clasico"
    def.x, def.y = ns.DEFAULT_POS[unit][1], ns.DEFAULT_POS[unit][2]
    return def
end

-- Corrige lo que venga roto de un guardado viejo o editado a mano
local function ValidDef(def, unit)
    if type(def) ~= "table" or type(def.nodes) ~= "table" or not ns.MATERIALS[def.material] then
        return ns.NewFrameDef(unit)
    end
    def.unit = unit
    def.w = math.max(40, tonumber(def.w) or 200)
    def.h = math.max(16, tonumber(def.h) or 60)
    def.x, def.y = tonumber(def.x) or ns.DEFAULT_POS[unit][1], tonumber(def.y) or ns.DEFAULT_POS[unit][2]
    if def.portrait ~= "3D" then def.portrait = "2D" end
    for id, n in pairs(def.nodes) do
        local ok = type(n) == "table" and ns.COMPONENTS[n.type] and tContains(ns.ZONES, n.zone)
            and (n.parent == "core" or def.nodes[n.parent]) and (n.zone ~= "inside" or n.parent == "core")
        if not ok then def.nodes[id] = nil end
    end
    return def
end

function ns.LoadDB()
    local db = ForeverUnitFramesDB
    if type(db) ~= "table" then db = {} end
    db.version = 1
    db.grid = math.max(2, math.min(64, tonumber(db.grid) or 16))
    if db.hideBlizzard == nil then db.hideBlizzard = true end
    if type(db.frames) ~= "table" then db.frames = {} end
    for _, unit in ipairs(ns.UNITS) do db.frames[unit] = ValidDef(db.frames[unit], unit) end
    ForeverUnitFramesDB = db
    ns.db = db
end

-- ==========================================
-- ARRANQUE
-- ==========================================
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" and arg == ADDON_NAME then
        self:UnregisterEvent("ADDON_LOADED")
        ns.LoadDB()
        ns.CreateUnitFrames()
        if ns.CreateOptions then ns.CreateOptions() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if ns.EditMode and ns.EditMode.active then ns.EditMode.Stop() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.pendingRebuild then ns.RebuildAll() end
        if ns.EditMode and ns.EditMode.needWatch then
            ns.EditMode.needWatch = false
            RegisterUnitWatch(ns.frames.target)
        end
    end
end)
