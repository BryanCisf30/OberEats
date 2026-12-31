# Ober Eats installer. Copies the mod into a port's folder and keeps a copy of any earlier version.
# Usage: install.ps1 [-Game "C:\path\to\port"]
param([string]$Game)
$ErrorActionPreference = 'Stop'
$es = (Get-UICulture).TwoLetterISOLanguageName -eq 'es'
function T($en, $sp) { if ($es) { $sp } else { $en } }
function Stop-Here($text) { Write-Host $text -ForegroundColor Red; exit 1 }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not $Game) {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = T 'Choose the folder of your GTA VI port (the one with its .exe and VISE)' 'Elige la carpeta de tu port de GTA VI (donde esta su .exe y VISE)'
    if ($dialog.ShowDialog() -ne 'OK') { Stop-Here (T 'Cancelled. Nothing was changed.' 'Cancelado. No se cambio nada.') }
    $Game = $dialog.SelectedPath
}
if (-not (Test-Path -LiteralPath $Game -PathType Container)) { Stop-Here (T "That folder does not exist: $Game" "Esa carpeta no existe: $Game") }
$Game = (Resolve-Path -LiteralPath $Game).ProviderPath
if ($Game.TrimEnd('\') -eq $here.TrimEnd('\')) { Stop-Here (T 'Choose the folder of the port, not the one of this mod.' 'Elige la carpeta del port, no la de este mod.') }

$scripts = Join-Path $Game 'scripts'
foreach ($lib in 'body_prop', 'game_ui', 'phone_app', 'vise_helpers') {
    if (-not (Test-Path -LiteralPath (Join-Path $scripts "lib\$lib.luau"))) {
        Stop-Here (T "VISE was not found in $Game. Install VISE 1.2.0 or newer first: https://github.com/letilav0/VISE" "No se encontro VISE en $Game. Instala antes VISE 1.2.0 o mas nuevo: https://github.com/letilav0/VISE")
    }
}

$source = foreach ($top in 'scripts', 'mods') { Get-ChildItem -LiteralPath (Join-Path $here $top) -Recurse -File }
if (-not $source) { Stop-Here (T 'The mod files are missing. Unzip the whole package first.' 'Faltan los archivos del mod. Descomprime primero todo el paquete.') }

# Models and textures are in use while the game runs.
$running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and (Split-Path -Parent $_.Path) -eq $Game }
if ($running) { Stop-Here (T 'Close the game and its launcher first.' 'Cierra antes el juego y su lanzador.') }

$backup = Join-Path $Game ('OberEats-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$saved = 0; $copied = 0
foreach ($file in $source) {
    $relative = $file.FullName.Substring($here.TrimEnd('\').Length + 1)
    $target = Join-Path $Game $relative
    if (Test-Path -LiteralPath $target) {
        if ((Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath $file.FullName).Hash) { continue }
        $keep = Join-Path $backup $relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $keep) | Out-Null
        Copy-Item -LiteralPath $target -Destination $keep
        $saved++
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath $file.FullName -Destination $target -Force
    $copied++
}
Write-Host (T "Ober Eats installed: $copied files copied." "Ober Eats instalado: $copied archivos copiados.") -ForegroundColor Green
if ($saved) { Write-Host (T "$saved earlier files are kept in $backup" "$saved archivos anteriores quedaron en $backup") }
