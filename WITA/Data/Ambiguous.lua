local _, ns = ...

-- Acronymes qui sont aussi des mots courants une fois écrits en minuscules
-- ("de", "ce", "ah"...). Ils ne sont remplacés que s'ils sont écrits en
-- MAJUSCULES ou avec la casse exacte du dictionnaire.
-- Les acronymes ajoutés par l'utilisateur (/wita add) ne sont pas concernés.
ns.Ambiguous = {
    ["de"] = true, -- Disenchant / préposition française
    ["ce"] = true, -- Cutting Edge / déterminant français
    ["ah"] = true, -- Auction House / interjection
    ["uh"] = true, -- Unholy / interjection
    ["mm"] = true, -- Marksmanship / "mm" (hésitation)
    ["st"] = true, -- Single Target / Saint
    ["dr"] = true, -- Diminishing Returns / Docteur
    ["pm"] = true, -- Private Message / heure ("3 pm")
    ["ms"] = true, -- Milliseconds / Ms.
    ["bs"] = true, -- Blacksmithing / "bs"
}
