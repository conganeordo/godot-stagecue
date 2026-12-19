param(
    [string]$OutDir,
    [string]$Revision = 'HEAD',
    [ValidatePattern('^\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?$')][string]$Version = '0.1.0'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PackageSpec.ps1')
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
if (-not $OutDir) { $OutDir = Join-Path $repo 'dist' }
$commit = (& git -C $repo rev-parse --verify --end-of-options "$Revision^{commit}")
if ($LASTEXITCODE -or -not $commit) { throw 'Expected a committed Git revision' }
$roots = @('LICENSE','README.md','addons/story_player','examples/minimal')
$entries = @(& git -C $repo ls-tree -r $commit -- $roots)
if ($LASTEXITCODE) { throw 'Could not enumerate the source tree' }
$files = @()
foreach ($entry in $entries) {
    if ($entry -cnotmatch '^100644 blob [a-f0-9]{40,64}\t(.+)$') { throw "Expected a regular source file: $entry" }
    $files += $Matches[1]
}
Assert-StoryPlayerFiles $files
$bad = @(& git -C $repo grep -I -n -E '(^|[^a-zA-Z0-9_])[A-Za-z]:[\\/]|res://(assets|demo|\.visual-preview)/|user://' $commit -- addons/story_player examples/minimal)
if ($LASTEXITCODE -eq 0) { throw "Machine/host-specific filepath in packaged code: $($bad[0])" }
if ($LASTEXITCODE -ne 1) { throw 'Could not audit resource references' }
[void][IO.Directory]::CreateDirectory($OutDir)
$out = (Resolve-Path -LiteralPath $OutDir).ProviderPath
$name = "StoryPlayer-Godot4.8-v$Version-mit.zip"
$zip = Join-Path $out $name
$sums = Join-Path $out 'SHA256SUMS.txt'
if ((Test-Path -LiteralPath $zip) -or (Test-Path -LiteralPath $sums)) { throw 'Use an empty output directory; no existing artifacts were overwritten' }
& git -C $repo archive --format=zip -9 "--output=$zip" $commit -- $roots
if ($LASTEXITCODE) { throw 'Archive creation failed' }
$digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
[IO.File]::WriteAllText($sums, "$digest  $name" + [char]10, (New-Object Text.UTF8Encoding($false)))
"Package: $zip"
"SHA-256: $digest"
"Revision: $commit"
"Whitelisted files: $($files.Count)"
