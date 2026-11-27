# WITA — What Is This Acronym

Addon World of Warcraft qui remplace les acronymes du chat par leur signification complète.

```
[Guilde] Bob: LFM HC, need DPS, PST
→ [Guilde] Bob: Recherche de joueurs supplémentaires Héroïque, need Dégâts par seconde, Contacte-moi en privé
```

## Structure

```
datas/wow_acronymes.csv      Source du dictionnaire (ACRONYME;Français;English)
tools/Build-Dictionary.ps1   Génère WITA/Data/Acronyms.lua depuis le CSV
WITA/                        Dossier de l'addon (à placer dans Interface/AddOns)
  WITA.toc
  Data/Acronyms.lua          (généré — ne pas éditer)
  Data/Ambiguous.lua         Acronymes remplacés seulement s'ils sont en MAJUSCULES
  Core.lua                   Initialisation, SavedVariables
  Expander.lua               Logique de remplacement
  ChatFilter.lua             Branchement sur les canaux de chat
  Commands.lua               Commandes /wita
```

## Installation (dev)

Créer un lien du dossier `WITA` vers le dossier AddOns du jeu (invite de commande admin) :

```bat
mklink /J "C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\WITA" "C:\Users\gschwarz\source\repos\WITA (What Is This Acronym)\WITA"
```

Puis `/reload` en jeu après chaque modification.

> Vérifier le numéro `## Interface` du `.toc` avec `/dump select(4, GetBuildInfo())` en jeu.

## Mettre à jour le dictionnaire

1. Éditer `datas/wow_acronymes.csv`
2. `powershell -ExecutionPolicy Bypass -File tools\Build-Dictionary.ps1`

## Commandes

| Commande | Effet |
|---|---|
| `/wita` | État + aide |
| `/wita on` / `off` | Active / désactive |
| `/wita mode replace` / `append` | `LFM` → `Looking For More` ou `LFM (Looking For More)` |
| `/wita lang auto` / `fr` / `en` | Langue des significations |
| `/wita color on` / `off` | Colore le texte remplacé |
| `/wita add <acr> <signification>` | Ajoute / surcharge un acronyme |
| `/wita remove <acr>` | Supprime un perso / désactive un défaut |
| `/wita restore <acr>` | Réactive un acronyme par défaut |
| `/wita list [texte]` | Recherche dans le dictionnaire |
| `/wita test <message>` | Teste le remplacement |
| `/wita reset` | Réinitialise la configuration |

## Règles de détection

- Mots entiers uniquement (`AFK` oui, `AFKing` non).
- Casse : exacte (`BRez`), MAJUSCULES (`LFM`), minuscules (`lfm`) ou majuscule initiale (`Lfm`).
- Les acronymes de `Data/Ambiguous.lua` (`de`, `ce`, `ah`…) ne sont remplacés qu'en MAJUSCULES ou casse exacte, pour ne pas casser les phrases normales.
- Les liens d'objets/sorts, couleurs, icônes, marqueurs de raid et URLs ne sont jamais modifiés.
- Les messages « secrets » de Midnight (contenu protégé en instance/combat) sont laissés tels quels.
