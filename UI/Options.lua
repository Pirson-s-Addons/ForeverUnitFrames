local ADDON_NAME, ns = ...
local L = ns.L

-- ==========================================
-- OPCIONES
-- ==========================================
-- Raiz "Acerca de" (UI/About.lua) y "General": abrir el modo edicion y ocultar los
-- marcos de Blizzard. Todo lo del diseno se hace en el modo edicion, no aqui.

local HEADER = "|cffC47FF3"
local LOGO = "Interface\\AddOns\\ForeverUnitFrames\\media\\logo"

local function CreateGeneral()
    local panel = CreateFrame("Frame")
    panel:Hide()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.OPTIONS_TITLE)

    local head = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    head:SetPoint("TOPLEFT", 16, -56)
    head:SetText(HEADER .. L.EDIT_HEADER .. "|r")
    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", 16, -78)
    desc:SetWidth(560)
    desc:SetJustifyH("LEFT")
    desc:SetText(L.EDIT_DESC)
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(200, 26)
    open:SetPoint("TOPLEFT", 16, -124)
    open:SetText(L.OPEN_EDIT)
    open:SetScript("OnClick", function()
        if SettingsPanel then SettingsPanel:Hide() end
        ns.EditMode.Start()
    end)

    local cb = CreateFrame("CheckButton", "ForeverUnitFrames_HideBlizzard", panel, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, -168)
    _G[cb:GetName() .. "Text"]:SetText(L.HIDE_BLIZZARD)
    cb:SetScript("OnClick", function(self) ns.db.hideBlizzard = self:GetChecked() and true or false end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.HIDE_BLIZZARD_TOOLTIP, nil, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel:SetScript("OnShow", function() cb:SetChecked(ns.db.hideBlizzard) end)
    return panel
end

function ns.CreateOptions()
    local root = ns.CreateAbout({
        name = "Forever Unit Frames",
        listName = "Forever Unit Frames",
        logo = LOGO,
        icon = LOGO,
        github = "https://github.com/Pirson-s-Addons/ForeverUnitFrames",
        curseforge = "https://www.curseforge.com/wow/addons/forever-unit-frames",
        commands = { { "/fuf", L.CMD_EDIT }, { "/fuf options", L.CMD_OPEN } },
    })
    local general = Settings.RegisterCanvasLayoutSubcategory(root, CreateGeneral(), L.GENERAL)

    SLASH_FOREVERUNITFRAMES1 = "/fuf"
    SlashCmdList.FOREVERUNITFRAMES = function(msg)
        if (msg or ""):lower():match("^%s*options") then
            Settings.OpenToCategory(general:GetID())
        else
            ns.EditMode.Toggle()
        end
    end
end

function ForeverUnitFrames_OnAddonCompartmentClick()
    if ns.EditMode then ns.EditMode.Toggle() end
end
