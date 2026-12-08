[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$GameRoot = 'E:\Games\Steam\steamapps\common\PBZ',
    [switch]$Update,
    [switch]$EnableWrites
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$workspace = Split-Path -Parent $PSScriptRoot
$source = Join-Path $workspace 'mod\PBZInventoryEditor'
$game = (Resolve-Path -LiteralPath $GameRoot).Path
$loader = Join-Path $game 'platform\steam\ue4ss'
$target = Join-Path $loader 'Mods\PBZInventoryEditor'
if (Get-CimInstance Win32_Process -Filter "Name = 'PBZ.exe'" -ErrorAction Stop) { throw 'Close PBZ before installing the preview.' }
if (-not (Test-Path -LiteralPath (Join-Path $loader 'UE4SS.dll') -PathType Leaf)) { throw 'Install the verified PBZ UE4SS loader first.' }
$exists = Test-Path -LiteralPath $target
if ($exists -and -not $Update) { throw 'PBZInventoryEditor already exists. Use -Update to verify and back up its files before replacement.' }
if ($Update -and -not $exists) { throw 'There is no preview to update.' }
if ($EnableWrites -and -not $Update) { throw 'The first installation must be read-only. Test it before updating with -EnableWrites.' }
$previous = $null
if ($Update) {
    $manifests = @(Get-ChildItem -LiteralPath (Join-Path $workspace 'private\installations') -Filter 'preview-*.json' | Sort-Object Name -Descending)
    foreach ($candidate in $manifests) {
        $record = Get-Content -LiteralPath $candidate.FullName -Raw | ConvertFrom-Json
        if ($record.Destination -eq $target -and $record.Status -like 'installed-*') { $previous = $record; break }
    }
    if (-not $previous) { throw 'No completed ownership manifest found for this preview. Inspect manually before updating.' }
    foreach ($file in $previous.Files) {
        $installed = Join-Path $target $file.RelativePath
        if ((Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash -ne $file.Sha256) {
            throw "Preview file changed since installation: $($file.RelativePath). Review it before overwriting."
        }
    }
}
foreach ($required in @('Scripts\main.lua', 'Scripts\inventory.lua', 'Scripts\catalog-view.lua', 'Scripts\quantity-policy.lua', 'Scripts\config.lua', 'Scripts\accessory-frames.lua', 'enabled.txt')) {
    if (-not (Test-Path -LiteralPath (Join-Path $source $required) -PathType Leaf)) { throw "Missing preview file: $required" }
}
if ((Get-Content -LiteralPath (Join-Path $source 'Scripts\config.lua') -Raw) -notmatch 'read_only\s*=\s*true') {
    throw 'The initial development preview must remain read-only.'
}
$operation = if ($EnableWrites) { 'Back up saves and existing mod, update inventory preview with writes enabled' } else { 'Back up saves and install/update read-only inventory preview' }
if (-not $PSCmdlet.ShouldProcess($target, $operation)) { return }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$saveRoot = Join-Path $game 'ProjectPBZ\Saved\SaveGames'
$backupRoot = Join-Path $workspace "private\backups\preview-$stamp\SaveGames"
$saves = @(Get-ChildItem -LiteralPath $saveRoot -Recurse -File)
if (-not ($saves | Where-Object Extension -eq '.sav')) { throw 'No saves found to back up.' }
foreach ($save in $saves) {
    $relative = [System.IO.Path]::GetRelativePath($saveRoot, $save.FullName)
    $backup = Join-Path $backupRoot $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $backup) -Force | Out-Null
    $hash = (Get-FileHash -LiteralPath $save.FullName -Algorithm SHA256).Hash
    Copy-Item -LiteralPath $save.FullName -Destination $backup
    if ($hash -ne (Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash -or
        $hash -ne (Get-FileHash -LiteralPath $save.FullName -Algorithm SHA256).Hash) {
        throw 'Save backup did not verify. Preview has not been installed.'
    }
}

$files = @(Get-ChildItem -LiteralPath $source -Recurse -File)
$stageRoot = Join-Path $workspace "private\staging\preview-$stamp"
$modBackupRoot = Join-Path $workspace "private\backups\preview-$stamp\PBZInventoryEditor"
if ($Update) {
    foreach ($file in $previous.Files) {
        $backup = Join-Path $modBackupRoot $file.RelativePath
        New-Item -ItemType Directory -Path (Split-Path -Parent $backup) -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $target $file.RelativePath) -Destination $backup
        if ((Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash -ne $file.Sha256) { throw 'Existing mod backup failed verification.' }
    }
}
$manifest = [ordered]@{ Status = 'installing'; Destination = $target; BackupRoot = $backupRoot; ModBackupRoot = $modBackupRoot; Files = @() }
$manifestPath = Join-Path $workspace "private\installations\preview-$stamp.json"
New-Item -ItemType Directory -Path (Split-Path -Parent $manifestPath) -Force | Out-Null
foreach ($file in $files) {
    $relative = [System.IO.Path]::GetRelativePath($source, $file.FullName)
    if ($Update -and (Test-Path -LiteralPath (Join-Path $target $relative)) -and $relative -notin $previous.Files.RelativePath) {
        throw "Unmanaged destination file would be overwritten: $relative"
    }
    $staged = Join-Path $stageRoot $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $staged) -Force | Out-Null
    Copy-Item -LiteralPath $file.FullName -Destination $staged
    if ($EnableWrites -and $relative -eq 'Scripts\config.lua') {
        $config = (Get-Content -LiteralPath $staged -Raw) -replace 'read_only\s*=\s*true', 'read_only = false'
        [System.IO.File]::WriteAllText($staged, $config, [System.Text.UTF8Encoding]::new($false))
    }
    $manifest.Files += [pscustomobject]@{ RelativePath = $relative; Sha256 = (Get-FileHash -LiteralPath $staged -Algorithm SHA256).Hash }
}
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8
if (Get-CimInstance Win32_Process -Filter "Name = 'PBZ.exe'" -ErrorAction Stop) { throw 'PBZ started during preparation. No mod files were copied.' }
foreach ($file in $manifest.Files) {
    $destination = Join-Path $target $file.RelativePath
    New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $stageRoot $file.RelativePath) -Destination $destination -Force
    if ((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ne $file.Sha256) {
        throw "Preview installation hash mismatch. Inspect $manifestPath for recovery."
    }
}
$manifest.Status = if ($EnableWrites) { 'installed-write-test' } else { 'installed-read-only' }
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8
Write-Output "Preview installed ($($manifest.Status)): $target"
Write-Output "Verified current save backup: $backupRoot"
Write-Output "Manifest: $manifestPath"
