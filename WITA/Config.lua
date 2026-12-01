-- ============================================================================
-- Config.lua : la page de configuration
-- Construit la page affichée dans Options > AddOns > WITA, et la synchronise
-- avec les réglages enregistrés (ns.db).
--
-- Notions d'interface WoW utilisées dans ce fichier :
--   Frame      : un cadre, le bloc de base de toute interface WoW. Les autres
--                éléments (bouton, case à cocher, zone de saisie...) sont
--                des variantes de Frame.
--   FontString : un texte affiché, rattaché à un cadre.
--   Texture    : une image ou une couleur unie, rattachée à un cadre.
--   Template   : un modèle prêt à l'emploi fourni par WoW
--                ("UICheckButtonTemplate" = case à cocher standard...).
--   SetPoint(point, relatif, pointRelatif, x, y) : positionne un élément
--                par rapport à un autre. Ex. SetPoint("TOPLEFT", a,
--                "BOTTOMLEFT", 0, -8) place le coin haut-gauche de
--                l'élément 8 pixels sous le coin bas-gauche de "a".
--                En WoW, y négatif = vers le bas.
--   SetScript("OnClick", fonction) : fonction appelée quand l'événement se
--                produit (clic, survol de la souris, saisie...).
-- ============================================================================

-- Voir Core.lua pour "...", et Locales.lua pour ns.L.
local ADDON_NAME, ns = ...
local L = ns.L

-- Page de configuration, intégrée dans Options > AddOns
-- (API Settings, ou InterfaceOptions sur les clients plus anciens).

local PANEL_TITLE = "WITA - What Is This Acronym"
local controls = {} -- éléments à resynchroniser avec ns.db (voir Refresh)

-- Lit le numéro de version écrit dans WITA.toc (## Version: ...).
-- Selon le client, la fonction s'appelle C_AddOns.GetAddOnMetadata (récent)
-- ou GetAddOnMetadata (ancien) : on prend celle qui existe.
local function GetVersion()
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return getMeta and getMeta(ADDON_NAME, "Version") or ""
end

-- À appeler après chaque modification d'un réglage.
-- rebuild = true quand la langue change : il faut alors reconstruire tout le
-- dictionnaire (Expander.lua). Sinon, vider le cache du filtre suffit.
-- Dans les deux cas, on rafraîchit la page (un réglage peut en influencer
-- un autre, ex. l'aperçu de couleur estompé si la coloration est désactivée).
local function Changed(rebuild)
    if rebuild then ns:RebuildLookup() else ns:InvalidateCache() end
    ns:RefreshConfig()
end

-- Crée un titre de section, placé sous l'élément "anchor".
-- "yOffset or -16" : -16 par défaut si yOffset n'est pas fourni.
local function CreateHeader(parent, text, anchor, yOffset)
    -- CreateFontString(nom, couche, police) : nil = pas de nom global ;
    -- "ARTWORK" est la couche de dessin ; "GameFontNormalLarge" est la
    -- police dorée des titres de WoW.
    local header = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, yOffset or -16)
    header:SetText(text)
    return header
end

-- Crée une case à cocher avec son libellé et, si fourni, une infobulle.
-- getter : fonction qui renvoie l'état actuel du réglage (coché ou non)
-- setter : fonction appelée avec le nouvel état quand on clique
-- Passer des fonctions plutôt que des valeurs permet d'utiliser la même
-- fonction CreateCheckbox pour n'importe quel réglage.
local function CreateCheckbox(parent, label, tooltip, getter, setter)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)

    local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    text:SetText(label)
    cb.label = text   -- gardé pour pouvoir placer d'autres éléments à côté
    -- Le texte est cliquable lui aussi
    -- (on agrandit la zone cliquable de la case vers la droite, de la largeur
    -- du texte ; une marge négative agrandit au lieu de réduire.)
    cb:SetHitRectInsets(0, -(text:GetStringWidth() + 6), 0, 0)

    if tooltip then
        -- Souris sur la case : on affiche l'infobulle standard de WoW
        -- (GameTooltip), avec le libellé en blanc (1, 1, 1 = rouge, vert,
        -- bleu au maximum) puis la description. Le "true" final de AddLine
        -- autorise le retour à la ligne des textes longs.
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tooltip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        -- Souris qui quitte la case : on cache l'infobulle.
        cb:SetScript("OnLeave", GameTooltip_Hide)
    end

    -- "x and true or false" convertit n'importe quelle valeur en vrai booléen
    -- (GetChecked peut renvoyer nil au lieu de false selon les clients).
    cb:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
    end)
    -- Chaque élément de la page a une fonction Refresh qui le remet en accord
    -- avec la sauvegarde (voir ns:RefreshConfig en bas du fichier).
    cb.Refresh = function(self) self:SetChecked(getter() and true or false) end

    controls[#controls + 1] = cb
    return cb
end

-- Couleurs : ns.db.colorHex est au format AARRGGBB ("ffc0c0c0").
-- WoW, lui, manipule les couleurs en trois nombres de 0 à 1 (rouge, vert,
-- bleu). Ces deux fonctions convertissent d'un format à l'autre.

-- "ffc0c0c0" -> 0.75, 0.75, 0.75
-- Le pattern ignore les deux premiers caractères (opacité, AA) et capture
-- les trois paires suivantes. tonumber(x, 16) lit un nombre hexadécimal
-- ("c0" = 192) ; divisé par 255, on obtient une valeur entre 0 et 1.
-- Une fonction Lua peut renvoyer plusieurs valeurs à la fois.
local function HexToRGB(hex)
    local r, g, b = (hex or ""):match("^%x%x(%x%x)(%x%x)(%x%x)$")
    if not r then return HexToRGB(ns.DEFAULTS.colorHex) end -- format invalide
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

-- 0.75, 0.75, 0.75 -> "ffc0c0c0"
-- byte() ramène la valeur entre 0 et 1 (math.max/min), la multiplie par 255
-- et l'arrondit (+ 0.5 puis math.floor). "%02x" écrit un nombre en
-- hexadécimal sur deux caractères (192 -> "c0", 5 -> "05").
local function RGBToHex(r, g, b)
    local function byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
    return ("ff%02x%02x%02x"):format(byte(r), byte(g), byte(b))
end

-- Ouvre le sélecteur de couleur du jeu. onChange(r, g, b) est appelé en
-- direct pendant le choix, et avec la couleur d'origine si on annule.
-- ColorPickerFrame est la fenêtre de choix de couleur fournie par WoW. Sa
-- façon de la configurer a changé selon les versions du client : on teste
-- si la nouvelle méthode existe avant de l'utiliser.
local function OpenColorPicker(r, g, b, onChange)
    local function apply()
        onChange(ColorPickerFrame:GetColorRGB())
    end
    local function cancel()
        onChange(r, g, b)   -- r, g, b = couleur de départ, gardée en mémoire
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

-- Crée le petit carré de couleur cliquable (l'aperçu de couleur).
-- getter    : renvoie la couleur actuelle (r, g, b)
-- setter    : reçoit la nouvelle couleur choisie
-- isEnabled : indique si la coloration est activée (sinon le carré est estompé)
local function CreateColorSwatch(parent, label, tooltip, getter, setter, isEnabled)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(18, 18)

    -- Deux textures superposées : une bordure grise qui remplit tout le
    -- bouton, et par-dessus la couleur, 2 pixels plus petite de chaque côté.
    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()   -- occupe toute la surface du bouton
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
        -- (SetAlpha règle l'opacité : 1 = opaque, 0.4 = transparent à 60 %).
        self:SetAlpha(isEnabled() and 1 or 0.4)
    end

    controls[#controls + 1] = swatch
    return swatch
end

-- Texte d'un mode dans la liste déroulante : son nom, puis l'exemple en gris.
-- L'exemple est recalculé à chaque fois : quand on change la langue des
-- significations, le rafraîchissement de la page (Changed) met donc aussi
-- la liste à jour.
local function ModeText(mode)
    return mode.label .. "  |cff888888" .. ns:GetModeExample(mode) .. "|r"
end

local function SetMode(value)
    ns.db.mode = value
    Changed()
end

-- Liste déroulante du mode d'affichage. Le système de menus a changé selon
-- les clients : nouveau (WowStyle1DropdownTemplate / MenuUtil) ou ancien
-- (UIDropDownMenu). On utilise celui qui est disponible.
local function CreateModeDropdown(parent)
    -- Un cadre invisible qui regroupe le libellé et la liste, pour pouvoir
    -- positionner les deux d'un coup.
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(300, 48)

    local label = container:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(L["Translation display:"])

    local dropdown
    -- pcall ("protected call") exécute une fonction en interceptant les
    -- erreurs : il renvoie false au lieu de bloquer l'addon si le modèle
    -- "WowStyle1DropdownTemplate" n'existe pas sur ce client.
    -- On utilise le nouveau système seulement si tout a fonctionné.
    if MenuUtil and pcall(function()
        dropdown = CreateFrame("DropdownButton", nil, container, "WowStyle1DropdownTemplate")
    end) and dropdown and dropdown.SetupMenu then
        -- Nouveau système : on décrit le contenu du menu une fois. Pour
        -- chaque mode, un bouton radio (un seul choix possible) avec une
        -- fonction "est-il sélectionné ?" et une fonction "le sélectionner".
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
        -- Ancien système : un nom global est obligatoire ("WITAModeDropdown"),
        -- et la fonction d'initialisation est rappelée à chaque ouverture
        -- du menu pour créer les lignes une par une.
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
        -- Ici, le texte affiché sur la liste fermée doit être mis à jour à la
        -- main.
        dropdown.Refresh = function(self)
            local mode = ns:GetDisplayMode(ns.db.mode)
            UIDropDownMenu_SetSelectedValue(self, ns.db.mode)
            UIDropDownMenu_SetText(self, mode and ModeText(mode) or ns.db.mode)
        end
    end

    controls[#controls + 1] = dropdown
    return container
end

-- Construit tout le contenu de la page, de haut en bas. Chaque élément est
-- positionné par rapport au précédent : déplacer un bloc déplace tout ce
-- qui est en dessous.
local function BuildContents(panel)
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)   -- 16 px du bord haut-gauche de la page
    title:SetText(PANEL_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Version " .. GetVersion() .. " - " .. L["Replaces chat acronyms with their full meaning."])

    -- Général ---------------------------------------------------------------
    local general = CreateHeader(panel, L["General"], subtitle, -20)

    -- "function(v) ns.db.enabled = v; Changed() end" est une fonction écrite
    -- sur une ligne : le ";" sépare deux instructions.
    local enabled = CreateCheckbox(panel, L["Enable WITA"], L["Turns acronym replacement on or off."],
        function() return ns.db.enabled end,
        function(v) ns.db.enabled = v; Changed() end)
    enabled:SetPoint("TOPLEFT", general, "BOTTOMLEFT", -2, -8)

    local color = CreateCheckbox(panel, L["Color added text"], L["Shows the added part (translation or acronym) in a different color."],
        function() return ns.db.color end,
        function(v) ns.db.color = v; Changed() end)
    color:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 0, -4)

    -- Le carré de couleur, placé à droite du libellé "Colorer le texte remplacé".
    local swatch = CreateColorSwatch(panel, L["Translated text color"],
        L["Click to choose the color of translations."],
        function() return HexToRGB(ns.db.colorHex) end,
        function(r, g, b) ns.db.colorHex = RGBToHex(r, g, b); Changed() end,
        function() return ns.db.color end)
    swatch:SetPoint("LEFT", color.label, "RIGHT", 10, 0)

    -- Changed(true) : la signification de certains acronymes change, il faut
    -- reconstruire le dictionnaire (comme pour la langue).
    local short = CreateCheckbox(panel, L["Use short texts"], L["Uses a shorter meaning when one exists (e.g. WTS: \"Sell\" instead of \"Want to sell\")."],
        function() return ns.db.short end,
        function(v) ns.db.short = v; Changed(true) end)
    short:SetPoint("TOPLEFT", color, "BOTTOMLEFT", 0, -4)

    local display = CreateModeDropdown(panel)
    display:SetPoint("TOPLEFT", short, "BOTTOMLEFT", 2, -8)

    -- Langue (boutons exclusifs), colonne de droite ---------------------------
    -- Placé au même niveau que "Général", décalé de 320 px vers la droite.
    local langHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    langHeader:SetPoint("TOPLEFT", general, "TOPLEFT", 320, 0)
    langHeader:SetText(L["Meaning language"])

    -- "Français" et "English" ne passent pas par L : chaque langue est
    -- volontairement écrite dans sa propre langue.
    local langs = {
        { value = "auto", label = L["Automatic (client language)"] },
        { value = "fr",   label = "Français" },
        { value = "en",   label = "English" },
    }
    -- Trois cases à cocher qui se comportent comme des boutons radio : une
    -- case est cochée si sa valeur est celle enregistrée. Cliquer enregistre
    -- sa valeur, et le rafraîchissement (Changed) décoche les deux autres.
    -- Chaque case est placée sous la précédente ("previous").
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
    -- Une case par groupe de canaux, d'après la liste de ChatFilter.lua.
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
    -- Une zone de saisie et, dessous, le résultat du remplacement en direct.
    local testHeader = CreateHeader(panel, L["Test"], previous)

    local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    input:SetSize(400, 22)
    input:SetPoint("TOPLEFT", testHeader, "BOTTOMLEFT", 6, -8)
    input:SetAutoFocus(false)   -- ne prend pas le clavier à l'ouverture de la page
    input:SetText("LFM HC, need DPS, PST")

    local preview = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    preview:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -6, -8)
    preview:SetWidth(560)
    preview:SetJustifyH("LEFT")

    local function UpdatePreview()
        preview:SetText(ns:Expand(input:GetText() or ""))
    end
    input:SetScript("OnTextChanged", UpdatePreview)          -- à chaque frappe
    input:SetScript("OnEscapePressed", input.ClearFocus)     -- Échap : quitter la saisie
    input:SetScript("OnEnterPressed", input.ClearFocus)      -- Entrée : idem
    -- L'aperçu doit aussi se mettre à jour quand un réglage change : on
    -- l'ajoute à la liste "controls" sous la forme d'une petite table qui a
    -- juste une fonction Refresh.
    controls[#controls + 1] = { Refresh = UpdatePreview }
end

-- Remet chaque élément de la page en accord avec les réglages enregistrés.
-- Appelée à l'ouverture de la page et après chaque modification.
function ns:RefreshConfig()
    if not self.db then return end   -- réglages pas encore chargés
    for _, control in ipairs(controls) do
        control:Refresh()
    end
end

-- Crée la page et l'ajoute au menu Options > AddOns. Appelée une seule fois,
-- au démarrage (voir Core.lua).
function ns:CreateConfigPanel()
    if self.configPanel then return end   -- déjà créée

    local panel = CreateFrame("Frame")
    panel.name = "WITA"   -- nom utilisé par l'ancien menu InterfaceOptions
    panel:Hide()
    BuildContents(panel)
    panel:SetScript("OnShow", function() ns:RefreshConfig() end)
    self.configPanel = panel

    -- Le menu des options a changé selon les clients : on utilise le nouveau
    -- (Settings) s'il existe, sinon l'ancien (InterfaceOptions).
    -- "Canvas layout" = une page dont on dessine soi-même tout le contenu.
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, PANEL_TITLE)
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory = category   -- gardé pour OpenConfig
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    else
        ns:Print("|cffff4444" .. L["Unable to add the configuration page to the AddOns menu."] .. "|r")
    end
end

-- Ouvre Options > AddOns > WITA.
-- Appelée par la commande /wita (Commands.lua).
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
