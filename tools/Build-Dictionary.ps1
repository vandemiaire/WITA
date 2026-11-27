<#
.SYNOPSIS
    Génère WITA/Data/Acronyms.lua à partir de datas/wow_acronymes.csv.

.DESCRIPTION
    Format du CSV (UTF-8, séparateur ';', sans en-tête) :
        ACRONYME;Traduction française;English expansion

    Usage (depuis la racine du dépôt) :
        powershell -ExecutionPolicy Bypass -File tools\Build-Dictionary.ps1
#>
param(
    [string]$CsvPath = (Join-Path $PSScriptRoot '..\datas\wow_acronymes.csv'),
    [string]$OutPath = (Join-Path $PSScriptRoot '..\WITA\Data\Acronyms.lua')
)

$ErrorActionPreference = 'Stop'

function ConvertTo-LuaString([string]$s) {
    return '"' + ($s -replace '\\', '\\' -replace '"', '\"') + '"'
}

$lines = Get-Content -LiteralPath $CsvPath -Encoding UTF8
$entries = New-Object System.Collections.Generic.List[string]
$seen = @{}
$lineNo = 0

foreach ($line in $lines) {
    $lineNo++
    if ([string]::IsNullOrWhiteSpace($line)) { continue }

    $parts = $line.Split(';')
    if ($parts.Count -ne 3) {
        Write-Warning "Ligne $lineNo ignoree (3 colonnes attendues) : $line"
        continue
    }

    $acr, $fr, $en = $parts | ForEach-Object { $_.Trim() }
    if (-not $acr) { continue }

    if ($seen.ContainsKey($acr)) {
        Write-Warning "Ligne $lineNo : doublon '$acr' ignore"
        continue
    }
    $seen[$acr] = $true

    $entries.Add("    { $(ConvertTo-LuaString $acr), $(ConvertTo-LuaString $fr), $(ConvertTo-LuaString $en) },")
}

$header = @(
    '-- FICHIER GENERE AUTOMATIQUEMENT par tools/Build-Dictionary.ps1'
    '-- Source : datas/wow_acronymes.csv - ne pas modifier a la main.'
    '-- Format : { acronyme, francais, anglais }'
    'local _, ns = ...'
    ''
    'ns.Acronyms = {'
)
$content = ($header + $entries + '}' + '') -join "`n"

$outDir = Split-Path -Parent $OutPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }

# UTF-8 sans BOM
[System.IO.File]::WriteAllText([System.IO.Path]::GetFullPath($OutPath), $content, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "$($entries.Count) acronymes ecrits dans $OutPath"
