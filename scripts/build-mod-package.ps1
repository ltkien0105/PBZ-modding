[CmdletBinding()]
param([ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')][string]$Version = '1.5.0')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$workspace = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $workspace 'dist'
$stage = Join-Path $dist ('stage-' + $Version + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$modPath = 'PBZInventoryEditor'
$source = Join-Path $workspace 'mod\PBZInventoryEditor'
$files = @('enabled.txt', 'Scripts\main.lua', 'Scripts\inventory.lua', 'Scripts\catalog-view.lua', 'Scripts\quantity-policy.lua', 'Scripts\config.lua', 'Scripts\accessory-frames.lua')
$main = Get-Content -LiteralPath (Join-Path $source 'Scripts\main.lua') -Raw
if ($main -notmatch ('local VERSION = "' + [regex]::Escape($Version) + '"')) { throw 'Release version does not match main.lua.' }
$guide = Get-Content -LiteralPath (Join-Path $workspace 'docs\player-guide.md') -Raw
if (-not $guide.StartsWith("# PBZ Inventory Editor $Version")) { throw 'Player guide version does not match the release.' }
# The Nexus upload kit is optional; when present its version and BBCode block are checked and exported.
$nexusPath = Join-Path $workspace 'docs\nexus-description.md'
$bbcode = $null
if (Test-Path -LiteralPath $nexusPath) {
    $nexus = Get-Content -LiteralPath $nexusPath -Raw
    if (-not $nexus.StartsWith("# PBZ Inventory Editor — upload kit $Version")) { throw 'Nexus upload kit version does not match the release.' }
    $bbcode = [regex]::Match($nexus, '(?s)```bbcode\r?\n(.*?)\r?\n```')
    if (-not $bbcode.Success) { throw 'Missing Nexus BBCode description.' }
}
foreach ($relative in $files) {
    $target = Join-Path (Join-Path $stage $modPath) $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $source $relative) -Destination $target
}
$configPath = Join-Path (Join-Path $stage $modPath) 'Scripts\config.lua'
$config = Get-Content -LiteralPath $configPath -Raw
$setting = '(?m)^\s*read_only\s*=\s*true\s*,'
if ([regex]::Matches($config, $setting).Count -ne 1) { throw 'Expected exactly one development read_only=true setting.' }
$config = [regex]::Replace($config, $setting, '    read_only = false,')
[System.IO.File]::WriteAllText($configPath, $config, [System.Text.UTF8Encoding]::new($false))
$archive = Join-Path $dist "PBZInventoryEditor-$Version.zip"
Compress-Archive -LiteralPath (Join-Path $stage $modPath) -DestinationPath $archive -Force
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
try {
    $expected = @($files | ForEach-Object { ($modPath + '\' + $_).Replace('\', '/') })
    $actual = @($zip.Entries | Where-Object { -not $_.FullName.EndsWith('/') } | ForEach-Object { $_.FullName.Replace('\', '/') })
    if ($actual.Count -ne $expected.Count -or @($actual | Sort-Object -Unique).Count -ne $expected.Count -or
        @(Compare-Object $expected $actual).Count) { throw 'Unexpected, missing or duplicate files in package.' }
    $manifestFiles = @()
    foreach ($entry in $zip.Entries | Where-Object { -not $_.FullName.EndsWith('/') }) {
        $relative = $entry.FullName.Replace('\', '/')
        $stagedFile = Join-Path $stage $relative
        $expectedHash = (Get-FileHash -LiteralPath $stagedFile -Algorithm SHA256).Hash.ToLowerInvariant()
        $stream = $entry.Open()
        $hasher = [System.Security.Cryptography.SHA256]::Create()
        try { $hash = [Convert]::ToHexString($hasher.ComputeHash($stream)).ToLowerInvariant() }
        finally { $stream.Dispose(); $hasher.Dispose() }
        if ($hash -ne $expectedHash -or $entry.Length -ne (Get-Item -LiteralPath $stagedFile).Length) {
            throw "Archive byte verification failed: $relative"
        }
        $manifestFiles += [ordered]@{ Path = $relative; Sha256 = $hash; Size = $entry.Length }
    }
} finally { $zip.Dispose() }
$checksum = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
"$checksum  $([System.IO.Path]::GetFileName($archive))" | Set-Content -LiteralPath ($archive + '.sha256') -Encoding ascii
$manifest = [ordered]@{ Name = 'PBZ Inventory Editor'; Version = $Version; Archive = [IO.Path]::GetFileName($archive);
    Sha256 = $checksum; WritesEnabled = $true; Files = $manifestFiles }
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath ($archive + '.manifest.json') -Encoding utf8
if ($bbcode) {
    [IO.File]::WriteAllText((Join-Path $dist "PBZInventoryEditor-$Version-nexus-description.txt"), $bbcode.Groups[1].Value, [Text.UTF8Encoding]::new($false))
}
Write-Output "Built release (not uploaded): $archive"
Write-Output "Verified entries and bytes: $($manifestFiles.Count)"
Write-Output "SHA-256: $checksum"
