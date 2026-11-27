local ADDON_NAME, ns = ...
local L = ns.L

-- Page de configuration, intégrée dans Options > AddOns
-- (API Settings, ou InterfaceOptions sur les clients plus anciens).

local PANEL_TITLE = "WITA - What Is This Acronym"
local controls = {} -- éléments à resynchroniser avec ns.db (voir Refresh)

local function GetVersion()
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return getMeta and getMeta(ADDON_NAME, "Version") or ""
end

local function Changed(rebuild)
    if rebuild then ns:RebuildLookup() else ns:InvalidateCache() end
    ns:RefreshConfig()
end

local function CreateHeader(parent, text, anchor, yOffset)
    local header = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, yOffset or -16)
    header:SetText(text)
    return header
end

local function CreateCheckbox(parent, label, tooltip, getter, setter)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)

    local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    text:SetText(label)
    cb.label = text
    -- Le texte est cliquable lui aussi
    cb:SetHitRectInsets(0, -(text:GetStringWidth() + 6), 0, 0)

    if tooltip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tooltip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", GameTooltip_Hide)
    end

    cb:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
    end)
    cb.Refresh = function(self) self:SetChecked(getter() and true or false) end

    controls[#controls + 1] = cb
    return cb
end

-- Couleurs : ns.db.colorHex est au format AARRGGBB ("ffc0c0c0").
local function HexToRGB(hex)
    local r, g, b = (hex or ""):match("^%x%x(%x%x)(%x%x)(%x%x)$")
    if not r then return HexToRGB(ns.DEFAULTS.colorHex) end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

local function RGBToHex(r, g, b)
    local function byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
    return ("ff%02x%02x%02x"):format(byte(r), byte(g), byte(b))
end

-- Ouvre le sélecteur de couleur du jeu. onChange(r, g, b) est appelé en
-- direct pendant le choix, et avec la couleur d'origine si on annule.
local function OpenColorPicker(r, g, b, onChange)
    local function apply()
        onChange(ColorPickerFrame:GetColorRGB())
    end
    local function cancel()
        onChange(r, g, b)
    end

    if ColorPickerFrame.SetupColorPickerAndShow then
        -- Clients récents
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b,
            hasOpacity = false,
            swatchFunc = apply,
            cancelFunc = cancel,
        })
    else
        -- Anciens clients
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.previousValues = { r, g, b }
        ColorPickerFrame.func = apply
        ColorPickerFrame.cancelFunc = cancel
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame:Hide() -- force OnShow pour prendre en compte les valeurs
        ColorPickerFrame:Show()
    end
end

local function CreateColorSwatch(parent, label, tooltip, getter, setter, isEnabled)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(18, 18)

    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.8, 0.8, 0.8)

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)

    swatch:SetScript("OnClick", function()
        local r, g, b = getter()
        OpenColorPicker(r, g, b, setter)
    end)
    swatch:SetScript("OnEnter", function(self)
        border:SetColorTexture(1, 0.82, 0) -- surbrillance dorée
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine(tooltip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    swatch:SetScript("OnLeave", function()
        border:SetColorTexture(0.8, 0.8, 0.8)
        GameTooltip:Hide()
    end)

    swatch.Refresh = function(self)
        fill:SetColorTexture(getter())
        -- Reste cliquable, mais estompé si la coloration est désactivée
        self:SetAlpha(isEnabled() and 1 or 0.4)
    end

    controls[#controls + 1] = swatch
    return swatch
end

local function ModeText(mode)
    return mode.label .. "  |cff888888" .. mode.example .. "|r"
end

local function SetMode(value)
    ns.db.mode = value
    Changed()
end

-- Liste déroulante du mode d'affichage. Le système de menus a changé selon
-- les clients : nouveau (WowStyle1DropdownTemplate / MenuUtil) ou ancien
-- (UIDropDownMenu). On utilise celui qui est disponible.
local function CreateModeDropdown(parent)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(300, 48)

    local label = container:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(L["Translation display:"])

    local dropdown
    if MenuUtil and pcall(function()
        dropdown = CreateFrame("DropdownButton", nil, container, "WowStyle1DropdownTemplate")
    end) and dropdown and dropdown.SetupMenu then
        dropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
        dropdown:SetWidth(280)
        dropdown:SetupMenu(function(_, root)
            for _, mode in ipairs(ns.DISPLAY_MODES) do
                root:CreateRadio(ModeText(mode),
                    function() return ns.db.mode == mode.value end,
                    function() SetMode(mode.value) end)
            end
        end)
        dropdown.Refresh = function(self) self:GenerateMenu() end
    else
        dropdown = CreateFrame("Frame", "WITAModeDropdown", container, "UIDropDownMenuTemplate")
        -- Le modèle a une marge interne d'environ 16 px à gauche
        dropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -16, -2)
        UIDropDownMenu_SetWidth(dropdown, 260)
        UIDropDownMenu_Initialize(dropdown, function(_, level)
            for _, mode in ipairs(ns.DISPLAY_MODES) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = ModeText(mode)
                info.value = mode.value
                info.checked = (ns.db.mode == mode.value)
                info.func = function() SetMode(mode.value) end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
        dropdown.Refresh = function(self)
            local mode = ns:GetDisplayMode(ns.db.mode)
            UIDropDownMenu_SetSelectedValue(self, ns.db.mode)
            UIDropDownMenu_SetText(self, mode and ModeText(mode) or ns.db.mode)
        end
    end

    controls[#controls + 1] = dropdown
    return container
end

local function BuildContents(panel)
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Version " .. GetVersion() .. " - " .. L["Replaces chat acronyms with their full meaning."])

    -- Général ---------------------------------------------------------------
    local general = CreateHeader(panel, L["General"], subtitle, -20)

    local enabled = CreateCheckbox(panel, L["Enable WITA"], L["Turns acronym replacement on or off."],
        function() return ns.db.enabled end,
        function(v) ns.db.enabled = v; Changed() end)
    enabled:SetPoint("TOPLEFT", general, "BOTTOMLEFT", -2, -8)

    local color = CreateCheckbox(panel, L["Color replaced text"], L["Shows meanings in a different color."],
        function() return ns.db.color end,
        function(v) ns.db.color = v; Changed() end)
    color:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 0, -4)

    local swatch = CreateColorSwatch(panel, L["Translated text color"],
        L["Click to choose the color of translations."],
        function() return HexToRGB(ns.db.colorHex) end,
        function(r, g, b) ns.db.colorHex = RGBToHex(r, g, b); Changed() end,
        function() return ns.db.color end)
    swatch:SetPoint("LEFT", color.label, "RIGHT", 10, 0)

    local display = CreateModeDropdown(panel)
    display:SetPoint("TOPLEFT", color, "BOTTOMLEFT", 2, -8)

    -- Langue (boutons exclusifs), colonne de droite ---------------------------
    local langHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    langHeader:SetPoint("TOPLEFT", general, "TOPLEFT", 320, 0)
    langHeader:SetText(L["Meaning language"])

    local langs = {
        { value = "auto", label = L["Automatic (client language)"] },
        { value = "fr",   label = "Français" },
        { value = "en",   label = "English" },
    }
    local previous = langHeader
    for i, lang in ipairs(langs) do
        local cb = CreateCheckbox(panel, lang.label, nil,
            function() return ns.db.lang == lang.value end,
            function() ns.db.lang = lang.value; Changed(true) end)
        if i == 1 then
            cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", -2, -8)
        else
            cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -4)
        end
        previous = cb
    end

    -- Canaux ----------------------------------------------------------------
    local channelsHeader = CreateHeader(panel, L["Processed channels"], display, -12)

    previous = channelsHeader
    for i, group in ipairs(ns.CHANNEL_GROUPS) do
        local cb = CreateCheckbox(panel, group.label, group.desc,
            function() return ns.db.channels[group.key] end,
            function(v) ns.db.channels[group.key] = v; Changed() end)
        if i == 1 then
            cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", -2, -8)
        else
            cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -4)
        end
        previous = cb
    end

    -- Test ------------------------------------------------------------------
    local testHeader = CreateHeader(panel, L["Test"], previous)

    local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    input:SetSize(400, 22)
    input:SetPoint("TOPLEFT", testHeader, "BOTTOMLEFT", 6, -8)
    input:SetAutoFocus(false)
    input:SetText("LFM HC, need DPS, PST")

    local preview = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    preview:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -6, -8)
    preview:SetWidth(560)
    preview:SetJustifyH("LEFT")

    local function UpdatePreview()
        preview:SetText(ns:Expand(input:GetText() or ""))
    end
    input:SetScript("OnTextChanged", UpdatePreview)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    controls[#controls + 1] = { Refresh = UpdatePreview }
end

function ns:RefreshConfig()
    if not self.db then return end
    for _, control in ipairs(controls) do
        control:Refresh()
    end
end

function ns:CreateConfigPanel()
    if self.configPanel then return end

    local panel = CreateFrame("Frame")
    panel.name = "WITA"
    panel:Hide()
    BuildContents(panel)
    panel:SetScript("OnShow", function() ns:RefreshConfig() end)
    self.configPanel = panel

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, PANEL_TITLE)
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    else
        ns:Print("|cffff4444" .. L["Unable to add the configuration page to the AddOns menu."] .. "|r")
    end
end

-- Ouvre Options > AddOns > WITA.
function ns:OpenConfig()
    if self.settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and self.configPanel then
        -- Appel doublé : contournement d'un bug connu du premier affichage
        InterfaceOptionsFrame_OpenToCategory(self.configPanel)
        InterfaceOptionsFrame_OpenToCategory(self.configPanel)
    else
        self:Print(L["Settings are in Options > AddOns > WITA."])
    end
end
