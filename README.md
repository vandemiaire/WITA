# WITA — What Is This Acronym

Addon World of Warcraft pour le serveur **WoW Forever** (`## Interface: 16001`) qui remplace les acronymes du chat par leur signification complète.

```
[Guilde] Bob: LFM HC, need DPS, PST
→ [Guilde] Bob: Recherche de joueurs en plus héroïque, need dégâts par seconde, contacte-moi en privé
```

## Structure

```
tools/wow_acronymes.csv      Source du dictionnaire (ACRONYME;Français;English[;Français abrégé;English short])
tools/Build-Dictionary.ps1   Génère WITA/Data/Acronyms.lua depuis le CSV
WITA/                        Dossier de l'addon (à placer dans Interface/AddOns)
  WITA.toc
  Data/Acronyms.lua          (généré — ne pas éditer)
  Data/Ambiguous.lua         Acronymes remplacés seulement s'ils sont en MAJUSCULES
  Core.lua                   Initialisation, SavedVariables
  Expander.lua               Logique de remplacement
  ChatFilter.lua             Branchement sur les canaux de chat (par groupe)
  Commands.lua               Commandes /wita, /wita on | off
  Config.lua                 Page de configuration (Options > AddOns)
```

## Configuration

Options du jeu > **AddOns** > **WITA**, ou `/wita`.

- Général : activer, colorer (carré de couleur cliquable pour choisir la teinte), utiliser les textes abrégés (`WTS` → `Vend` au lieu de `Cherche à vendre`, pour les acronymes qui ont une forme abrégée)
- Affichage (liste déroulante) : `LFM (Looking for more)`, `LFM [Looking for more]`, `LFM « Looking for more »`, `Looking for more (LFM)` ou `Looking for more`
- Langue : automatique, français, anglais
- Canaux traités :
  - **Canaux** : Général, Commerce, canaux perso, communautés
  - **Dire / Crier** : dire, crier, emotes
  - **Guilde** : guilde (y compris le maître de guilde) et officiers
  - **Chuchoter** : chuchotements reçus/envoyés, Battle.net
  - **Groupe et raid** : groupe, raid, avertissement de raid, instance, champ de bataille, chefs compris
- Zone de test avec aperçu en direct

## Installation (dev)

Créer un lien du dossier `WITA` vers le dossier AddOns du jeu (invite de commande admin) :

```bat
mklink /J "<dossier WoW Forever>\Interface\AddOns\WITA" "C:\Users\gschwarz\source\repos\WITA (What Is This Acronym)\WITA"
```

Puis `/reload` en jeu après chaque modification.

> Vérifier le numéro `## Interface` du `.toc` avec `/dump select(4, GetBuildInfo())` en jeu.

## Mettre à jour le dictionnaire

1. Éditer `tools/wow_acronymes.csv`
2. `powershell -ExecutionPolicy Bypass -File tools\Build-Dictionary.ps1`

## Commandes

Tous les autres réglages se font dans la page de configuration.

| Commande | Effet |
|---|---|
| `/wita` | Ouvre la page de configuration |
| `/wita on` / `off` | Active / désactive l'addon |

## Règles de détection

- Mots entiers uniquement (`AFK` oui, `AFKing` non).
- Casse : exacte (`BRez`), MAJUSCULES (`LFM`), minuscules (`lfm`) ou majuscule initiale (`Lfm`).
- Les acronymes de `Data/Ambiguous.lua` (`de`, `ce`, `ah`…) ne sont remplacés qu'en MAJUSCULES ou casse exacte, pour ne pas casser les phrases normales.
- Les liens d'objets/sorts, couleurs, icônes, marqueurs de raid et URLs ne sont jamais modifiés.
- Les messages « secrets » de Midnight (contenu protégé en instance/combat) sont laissés tels quels.
