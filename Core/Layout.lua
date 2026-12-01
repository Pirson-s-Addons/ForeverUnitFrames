local _, ns = ...

-- ==========================================
-- DISENO POR ZONAS
-- ==========================================
-- Un marco es un nucleo (caja w x h) con componentes colgados en zonas. Cada componente
-- tiene padre (el nucleo u otro componente) y zona:
--   inside            solo en el nucleo: el retrato a la izquierda, el resto apilado
--   top/bottom        horizontal, ocupa el ancho del padre, crece hacia fuera
--   left/right        vertical, ocupa el alto del padre, crece hacia fuera
-- Funcion pura (sin API del juego): devuelve rectangulos relativos a la esquina superior
-- izquierda del nucleo, con y hacia abajo. Se prueba fuera del juego.

ns.ZONES = { "inside", "top", "bottom", "left", "right" }
local GAP, PAD = 2, 4

local function Children(nodes, parent, zone)
    local list = {}
    for id, n in pairs(nodes) do
        if n.parent == parent and n.zone == zone then list[#list + 1] = id end
    end
    table.sort(list, function(a, b)
        local oa, ob = nodes[a].order or 0, nodes[b].order or 0
        if oa ~= ob then return oa < ob end
        return tostring(a) < tostring(b)
    end)
    return list
end
ns.Children = Children

function ns.Layout(def)
    local nodes, rects = def.nodes, {}
    rects.core = { x = 0, y = 0, w = def.w, h = def.h, orient = "HORIZONTAL" }

    -- Dentro del nucleo: retratos a la izquierda (cuadrados), el resto en filas por peso
    local x, inner = PAD, {}
    local ih = def.h - 2 * PAD
    for _, id in ipairs(Children(nodes, "core", "inside")) do
        if nodes[id].type == "portrait" then
            rects[id] = { x = x, y = PAD, w = ih, h = ih, orient = "HORIZONTAL" }
            x = x + ih + GAP
        else
            inner[#inner + 1] = id
        end
    end
    local total = 0
    for _, id in ipairs(inner) do total = total + (nodes[id].size or 1) end
    local y, free = PAD, ih - GAP * math.max(0, #inner - 1)
    for _, id in ipairs(inner) do
        local h = free * (nodes[id].size or 1) / total
        rects[id] = { x = x, y = y, w = def.w - x - PAD, h = h, orient = "HORIZONTAL" }
        y = y + h + GAP
    end

    -- Zonas de fuera, en anchura: el padre siempre tiene su rectangulo antes que sus hijos
    local queue, head = { "core" }, 1
    while queue[head] do
        local pid = queue[head]; head = head + 1
        local p = rects[pid]
        for _, zone in ipairs({ "top", "bottom", "left", "right" }) do
            local off = GAP
            for _, id in ipairs(Children(nodes, pid, zone)) do
                local s = nodes[id].size or 16
                if zone == "top" then
                    rects[id] = { x = p.x, y = p.y - off - s, w = p.w, h = s, orient = "HORIZONTAL" }
                elseif zone == "bottom" then
                    rects[id] = { x = p.x, y = p.y + p.h + off, w = p.w, h = s, orient = "HORIZONTAL" }
                elseif zone == "left" then
                    rects[id] = { x = p.x - off - s, y = p.y, w = s, h = p.h, orient = "VERTICAL" }
                else
                    rects[id] = { x = p.x + p.w + off, y = p.y, w = s, h = p.h, orient = "VERTICAL" }
                end
                off = off + s + GAP
                queue[#queue + 1] = id
            end
        end
        -- lo de dentro del nucleo tambien puede tener hijos fuera
        if pid == "core" then
            for _, id in ipairs(Children(nodes, "core", "inside")) do queue[#queue + 1] = id end
        end
    end
    return rects
end

-- Borra un nodo y todo lo que cuelga de el
function ns.RemoveNode(nodes, id)
    for cid, n in pairs(nodes) do
        if n.parent == id then ns.RemoveNode(nodes, cid) end
    end
    nodes[id] = nil
end

-- Nuevo id: el mayor numero usado + 1 (los ids son cadenas para que sobrevivan al guardado)
function ns.NewNodeId(nodes)
    local max = 0
    for id in pairs(nodes) do max = math.max(max, tonumber(id) or 0) end
    return tostring(max + 1)
end

-- Siguiente posicion en una zona (al final de la cola)
function ns.NextOrder(nodes, parent, zone)
    local list = Children(nodes, parent, zone)
    return #list > 0 and (nodes[list[#list]].order or 0) + 1 or 1
end
