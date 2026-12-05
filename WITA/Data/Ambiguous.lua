local _, ns = ...

-- Acronymes qui sont aussi des mots courants une fois écrits en minuscules
-- ("de", "ce", "ah"...). Ils ne sont remplacés que s'ils sont écrits en
-- MAJUSCULES ou avec la casse exacte du dictionnaire.
ns.Ambiguous = {
    ["de"] = true, -- Disenchant / préposition française
    ["ce"] = true, -- Cutting Edge / déterminant français
    ["ah"] = true, -- Auction House / interjection
    ["uh"] = true, -- Unholy / interjection
    ["mm"] = true, -- Marksmanship / "mm" (hésitation)
    ["st"] = true, -- Single Target / Saint
    ["pm"] = true, -- Private Message / heure ("3 pm")
    ["ms"] = true, -- Milliseconds / Ms.
    ["bs"] = true, -- Blacksmithing / "bs"
    ["bow"] = true, -- Bind on Warband / arc (anglais)
    ["los"] = true, -- Line of Sight / article espagnol
    ["rio"] = true, -- Raider.IO / rivière (espagnol, portugais)
    ["hot"] = true, -- Heal over Time / chaud (anglais)
    ["mop"] = true, -- Mists of Pandaria / serpillière (anglais)
    ["og"] = true, -- Orgrimmar / argot « og » (original)
    ["cd"] = true, -- Cooldown / « cd » écrit en minuscules hors contexte (disque, abréviation...)
}
