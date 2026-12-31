# Ober Eats installer. Finds the PC ports of GTA VI on this computer, lets you choose one, copies the mod into it and
# keeps a copy of any earlier version. With -Uninstall it takes the mod out instead.
# Usage: install.ps1 [-Uninstall] [-Game "C:\path\to\port"] [-Search "C:\only\look\here"]
param([string]$Game, [string[]]$Search, [switch]$Uninstall)
$ErrorActionPreference = 'Stop'
function Stop-Here($text) { Write-Host $text -ForegroundColor Red; exit 1 }
function Stop-Cancelled { Stop-Here 'Cancelled. Nothing was changed.' }
function Read-Choice($text) {
    $answer = Read-Host $text
    # With no one at the keyboard there is no answer to wait for.
    if (-not $answer -and [Console]::IsInputRedirected) { Stop-Cancelled }
    return "$answer".Trim()
}
$here = (Split-Path -Parent $MyInvocation.MyCommand.Path).TrimEnd('\')
$libs = 'body_prop', 'game_ui', 'phone_app', 'vise_helpers'
$likely = 'Grand ?Theft ?Auto ?(VI|6)\b|\bGTA[ _-]?(VI|6)\b|vodka|tequila'

# --- Finding the ports ---------------------------------------------------------------------------------------------

function Get-Folders($path) {
    Get-ChildItem -LiteralPath $path -Directory -ErrorAction SilentlyContinue |
        Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | ForEach-Object { $_.FullName }
}
# A port is a folder with a program of its own and VISE, or with a launcher that has no VISE yet.
function Get-Port($path) {
    $path = $path.TrimEnd('\')
    if ($path -eq $here -or -not (Test-Path -LiteralPath $path -PathType Container)) { return }
    $programs = @(Get-ChildItem -LiteralPath $path -Filter *.exe -File -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName })
    if (-not $programs) { return }
    $missing = @($libs | Where-Object { -not (Test-Path -LiteralPath "$path\scripts\lib\$_.luau") })
    $launcher = $programs | Where-Object { $_ -like '*-launcher' } | Select-Object -First 1
    $core = Test-Path -LiteralPath "$path\vise_core.dll"
    if ($missing -and -not $core -and -not ($launcher -and $path -match $likely)) { return }
    $name = if ($launcher) { $launcher -replace '-launcher$', '' } else { Split-Path -Leaf $path }
    $vise = $null
    if (Test-Path -LiteralPath "$path\vise-bundle.json") {
        try { $vise = (Get-Content -LiteralPath "$path\vise-bundle.json" -Raw | ConvertFrom-Json).version } catch { }
    }
    $mod = $null
    $main = "$path\scripts\OberEats_Backpack.luau"
    if (Test-Path -LiteralPath $main) {
        $mod = if ("$(Get-Content -LiteralPath $main -TotalCount 1)" -match 'Ober Eats ([\d.]+)') { $Matches[1] } else { '?' }
    }
    [pscustomobject]@{ Path = $path; Name = $name.Substring(0, 1).ToUpper() + $name.Substring(1); Vise = $vise; Mod = $mod; Ready = -not $missing }
}
# The folder itself, the ones inside it and the ones inside those.
function Get-PortsUnder($path) {
    $port = Get-Port $path
    if ($port) { return $port }
    foreach ($child in Get-Folders $path) {
        $port = Get-Port $child
        if ($port) { $port } else { foreach ($inner in Get-Folders $child) { Get-Port $inner } }
    }
}
function Find-Ports {
    $places = New-Object Collections.Generic.List[string]
    $last = $null
    # What VISE Manager remembers.
    try {
        $settings = Get-Content -LiteralPath "$env:LOCALAPPDATA\VISE\manager-settings.json" -Raw | ConvertFrom-Json
        $last = "$($settings.last_runner)".TrimEnd('\')
        foreach ($known in @($settings.last_runner) + @($settings.custom_runners | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.path } })) {
            if ($known) { $places.Add($known) }
        }
        if ($settings.game_dir) { $places.Add((Split-Path -Parent $settings.game_dir)) }
    } catch { }
    # What Windows has installed.
    foreach ($root in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\Software') {
        Get-ItemProperty "$root\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
            Where-Object { $_.InstallLocation -and "$($_.DisplayName)" -match $likely } |
            ForEach-Object { $places.Add($_.InstallLocation.Trim('"')) }
    }
    # Shortcuts.
    try {
        $shell = New-Object -ComObject WScript.Shell
        foreach ($folder in 'Desktop', 'CommonDesktopDirectory', 'Programs', 'CommonPrograms') {
            $folder = [Environment]::GetFolderPath($folder)
            if (-not $folder) { continue }
            foreach ($link in Get-ChildItem -LiteralPath $folder -Filter *.lnk -Recurse -ErrorAction SilentlyContinue) {
                $target = $shell.CreateShortcut($link.FullName).TargetPath
                if ($target -match "$likely|\\VISE" -and $target -like '*.exe') { $places.Add((Split-Path -Parent $target)) }
            }
        }
    } catch { }
    # Next to this installer, and the usual folders of the user.
    $places.Add((Split-Path -Parent $here))
    foreach ($folder in "$env:USERPROFILE\Downloads", [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments')) {
        if ($folder) { $places.Add($folder) }
    }
    # Folders named after the game on each disk: D:\GTA VI, D:\Games\GTA VI.
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if ($drive.DriveType -ne 'Fixed' -or -not $drive.IsReady) { continue }
        foreach ($top in Get-Folders $drive.RootDirectory.FullName) {
            if ((Split-Path -Leaf $top) -match $likely) { $places.Add($top); continue }
            if ($top -eq $env:SystemRoot) { continue }
            foreach ($inner in Get-Folders $top) { if ((Split-Path -Leaf $inner) -match $likely) { $places.Add($inner) } }
        }
    }
    $seen = @{}
    $found = foreach ($place in $places) {
        $place = "$place".TrimEnd('\')
        if (-not $place -or $seen["place $place"]) { continue }
        $seen["place $place"] = $true
        foreach ($port in Get-PortsUnder $place) { if (-not $seen[$port.Path]) { $seen[$port.Path] = $true; $port } }
    }
    # First those that are ready, and among them the one used last.
    @($found | Sort-Object @{ Expression = { -not $_.Ready } }, @{ Expression = { $_.Path -ne $last } }, Path)
}
function Select-Folder($start) {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Choose the folder of your GTA VI port (the one with its .exe and VISE)'
    if ($start) { $dialog.SelectedPath = $start }
    if ($dialog.ShowDialog() -eq 'OK') { $dialog.SelectedPath }
}
function Select-Port($ports) {
    while ($true) {
        Write-Host ''
        if ($ports) {
            Write-Host $(if ($Uninstall) { 'Where do you want to remove Ober Eats from?' } else { 'Where do you want to install Ober Eats?' })
            Write-Host ''
            for ($i = 0; $i -lt $ports.Count; $i++) {
                $port = $ports[$i]
                $notes = @()
                if ($port.Ready) { $notes += if ($port.Vise) { "VISE $($port.Vise)" } else { 'VISE' } } else { $notes += 'VISE is missing' }
                if ($port.Mod) { $notes += 'has Ober Eats' + " $($port.Mod)" }
                Write-Host ("  {0}. {1}  ({2})" -f ($i + 1), $port.Name, ($notes -join ', ')) -ForegroundColor $(if ($port.Ready -or $Uninstall) { 'Cyan' } else { 'DarkGray' })
                Write-Host "     $($port.Path)" -ForegroundColor DarkGray
            }
        } elseif ($Uninstall) { Write-Host 'No port with Ober Eats was found on this computer.' -ForegroundColor Yellow }
        else { Write-Host 'No GTA VI port was found on this computer.' -ForegroundColor Yellow }
        Write-Host '  F. Choose the folder myself'
        Write-Host '  X. Cancel'
        Write-Host ''
        $answer = Read-Choice $(if ($ports) { "Number, F or X (Enter = 1)" } else { 'F or X' })
        if ($answer -eq 'X') { Stop-Cancelled }
        if ($answer -eq 'F') {
            $picked = Select-Folder $(if ($ports) { Split-Path -Parent $ports[0].Path })
            if (-not $picked) { continue }
            # The game's folder is as good as the port's when the port is inside it.
            $inside = @(Get-PortsUnder $picked)
            if ($inside.Count -eq 1) { $port = $inside[0] }
            elseif ($inside) { $ports = $inside; continue }
            else { Write-Host "There is no GTA VI port in $picked" -ForegroundColor Yellow; continue }
        } else {
            if (-not $answer) { $answer = '1' }
            $number = 0
            if (-not $ports -or -not [int]::TryParse($answer, [ref]$number) -or $number -lt 1 -or $number -gt $ports.Count) {
                Write-Host 'That is not one of the options.' -ForegroundColor Yellow
                continue
            }
            $port = $ports[$number - 1]
        }
        if ($port.Ready -or $Uninstall) { return $port.Path }
        Write-Host "$($port.Name) has no VISE. Install VISE 1.2.0 or newer in it first: https://github.com/letilav0/VISE" -ForegroundColor Yellow
    }
}

# --- Waiting for the port to be closed -----------------------------------------------------------------------------

function Get-Running($path) {
    $inside = $path.TrimEnd('\') + '\'
    $programs = @(Get-ChildItem -LiteralPath $path -Filter *.exe -File -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName })
    @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $file = $null
        try { $file = $_.Path } catch { }
        # Windows hides the path of a program opened as administrator: go by its name.
        if ($file) { $file.StartsWith($inside, 'OrdinalIgnoreCase') } else { $programs -contains $_.ProcessName }
    })
}
function Wait-Closed($path, $seconds) {
    for ($i = 0; $i -lt $seconds * 2; $i++) {
        if (-not (Get-Running $path)) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return -not (Get-Running $path)
}
# Models and textures are in use while the game runs.
function Wait-Port($path) {
    while ($true) {
        $running = @(Get-Running $path)
        if (-not $running) { return }
        $names = ($running | ForEach-Object { $_.ProcessName } | Sort-Object -Unique) -join ', '
        $game = @($running | Where-Object { $_.ProcessName -notlike '*launcher*' -and $_.ProcessName -notlike '*manager*' })
        Write-Host ''
        Write-Host "This port is open: $names" -ForegroundColor Yellow
        if ($game) { Write-Host 'Save your game before closing it: what is not saved is lost.' -ForegroundColor Yellow }
        Write-Host '  1. I have closed it, try again'
        Write-Host '  2. Close it for me'
        Write-Host '  X. Cancel'
        switch (Read-Choice '1, 2 or X (Enter = 1)') {
            'X' { Stop-Cancelled }
            '2' {
                Write-Host 'Closing...'
                foreach ($process in $running) { try { [void]$process.CloseMainWindow() } catch { } }
                if (Wait-Closed $path 10) { break }
                $question = if ($game) { 'It is still open. Force it to close? Unsaved progress is lost (Y/N)' }
                    else { 'It is still open. Force it to close? (Y/N)' }
                if ((Read-Choice $question) -notin 'Y', 'YES') { break }
                foreach ($process in Get-Running $path) { try { Stop-Process -Id $process.Id -Force } catch { } }
                if (-not (Wait-Closed $path 5)) {
                    Write-Host 'It could not be closed. Close it yourself and try again.' -ForegroundColor Yellow
                }
            }
        }
    }
}

# --- Uninstalling --------------------------------------------------------------------------------------------------

# Everything of the mod, also from other versions of it. The settings (scripts\.data) and the progress, which is inside
# the story save, are not touched.
function Get-ModFiles($path) {
    $files = foreach ($pattern in 'scripts\OberEats_*', 'scripts\OberEats-*', 'scripts\lib\OberEats_*', 'scripts\media\oe_paid.wav', 'scripts\media\oe_od_*',
        'scripts\media\ober_eats_icon.png', 'mods\stream\addon\ober_eats_*') {
        $folder = Join-Path $path (Split-Path -Parent $pattern)
        if (Test-Path -LiteralPath $folder) { Get-ChildItem -LiteralPath $folder -Filter (Split-Path -Leaf $pattern) -File }
    }
    $files += foreach ($folder in 'scripts\media\oe_cast', 'mods\textures\OberEats') {
        if (Test-Path -LiteralPath "$path\$folder") { Get-ChildItem -LiteralPath "$path\$folder" -Recurse -File }
    }
    @($files)
}
function Remove-Mod($path) {
    $files = @(Get-ModFiles $path)
    if (-not $files) { Write-Host "Ober Eats is not installed in $path" -ForegroundColor Yellow; return }
    Write-Host ''
    Write-Host "$($files.Count) files of Ober Eats will be removed from $path"
    Write-Host 'Your save and your settings stay.'
    if ((Read-Choice 'Go on? (Y/N)') -notin 'Y', 'YES') { Stop-Cancelled }
    $backup = "$path\OberEats-backup-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
    $removed = 0; $kept = 0
    while ($true) {
        Wait-Port $path
        try {
            foreach ($file in $files) {
                if (-not (Test-Path -LiteralPath $file.FullName)) { continue }
                $relative = $file.FullName.Substring($path.Length + 1)
                $own = Join-Path $here $relative
                # What this package cannot put back is kept: another version, or files somebody added or changed.
                if ((Test-Path -LiteralPath $own) -and (Get-FileHash -LiteralPath $own).Hash -eq (Get-FileHash -LiteralPath $file.FullName).Hash) {
                    Remove-Item -LiteralPath $file.FullName -Force
                } else {
                    $keep = Join-Path $backup $relative
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $keep) | Out-Null
                    Move-Item -LiteralPath $file.FullName -Destination $keep -Force
                    $kept++
                }
                $removed++
            }
            break
        } catch {
            Write-Host ''
            Write-Host "A file could not be removed: $($_.Exception.Message)" -ForegroundColor Yellow
            if ((Read-Choice 'Enter = try again, X = stop here') -eq 'X') {
                Stop-Here 'Some files are still there. Run the uninstaller again to finish.'
            }
        }
    }
    foreach ($folder in 'scripts\media\oe_cast', 'mods\textures\OberEats') {
        $folder = "$path\$folder"
        if ((Test-Path -LiteralPath $folder) -and -not (Get-ChildItem -LiteralPath $folder -Recurse -File -Force)) { Remove-Item -LiteralPath $folder -Recurse -Force }
    }
    Write-Host ''
    Write-Host "Ober Eats was removed from $path ($removed files)." -ForegroundColor Green
    if ($kept) { Write-Host "Files that are not in this package were kept ($kept) in $backup" }
}

# --- Installing ----------------------------------------------------------------------------------------------------

$source = @(foreach ($top in 'scripts', 'mods') { if (Test-Path -LiteralPath "$here\$top") { Get-ChildItem -LiteralPath "$here\$top" -Recurse -File } })
if (-not $source -and -not $Uninstall) { Stop-Here 'The mod files are missing. Unzip the whole package first.' }

if (-not $Game) {
    Write-Host 'Looking for GTA VI ports...'
    $ports = if ($Search) { @($Search | ForEach-Object { Get-PortsUnder $_ } | Sort-Object @{ Expression = { -not $_.Ready } }, Path) } else { Find-Ports }
    if ($Uninstall) { $ports = @($ports | Where-Object { $_ -and $_.Mod }) }
    $Game = Select-Port @($ports)
}
if (-not (Test-Path -LiteralPath $Game -PathType Container)) { Stop-Here "That folder does not exist: $Game" }
$Game = (Resolve-Path -LiteralPath $Game).ProviderPath.TrimEnd('\')
if ($Game -eq $here) { Stop-Here 'Choose the folder of the port, not the one of this mod.' }
if ($Uninstall) { Remove-Mod $Game; exit 0 }
foreach ($lib in $libs) {
    if (-not (Test-Path -LiteralPath "$Game\scripts\lib\$lib.luau")) {
        Stop-Here "VISE was not found in $Game. Install VISE 1.2.0 or newer first: https://github.com/letilav0/VISE"
    }
}

$backup = "$Game\OberEats-backup-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
$saved = 0; $copied = 0
while ($true) {
    Wait-Port $Game
    try {
        foreach ($file in $source) {
            $relative = $file.FullName.Substring($here.Length + 1)
            $target = Join-Path $Game $relative
            if (Test-Path -LiteralPath $target) {
                if ((Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath $file.FullName).Hash) { continue }
                $keep = Join-Path $backup $relative
                if (-not (Test-Path -LiteralPath $keep)) {
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $keep) | Out-Null
                    Copy-Item -LiteralPath $target -Destination $keep
                    $saved++
                }
            }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            Copy-Item -LiteralPath $file.FullName -Destination $target -Force
            $copied++
        }
        break
    } catch {
        # Files already copied are the same by now, so trying again goes on where it stopped.
        Write-Host ''
        Write-Host "A file could not be copied: $($_.Exception.Message)" -ForegroundColor Yellow
        if ((Read-Choice 'Enter = try again, X = stop here') -eq 'X') {
            Stop-Here 'The installation is incomplete. Run the installer again to finish it.'
        }
    }
}
Write-Host ''
Write-Host "Ober Eats is installed in $Game ($copied files copied)." -ForegroundColor Green
if ($saved) { Write-Host "Earlier files kept ($saved) in $backup" }
