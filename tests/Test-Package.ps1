param(
    [Parameter(Mandatory=$true)][string]$Zip,
    [string]$Godot = 'godot',
    [switch]$HeadlessOnly
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../tools/PackageSpec.ps1')
$archive = (Resolve-Path -LiteralPath $Zip).ProviderPath
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipFile = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    $files = @()
    foreach ($entry in $zipFile.Entries) {
        $path = $entry.FullName
        if ($path.EndsWith('/')) {
            if ($path -cnotmatch '^(addons/|addons/story_player/|addons/story_player/(runtime|language|presentation|stage|integration)/|examples/|examples/minimal/)$') { throw "Unexpected package directory: $path" }
        } else { $files += $path }
    }
    Assert-StoryPlayerFiles $files
} finally { $zipFile.Dispose() }
$shaPath = Join-Path (Split-Path -Parent $archive) 'SHA256SUMS.txt'
if (Test-Path -LiteralPath $shaPath -PathType Leaf) {
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant()
    $name = Split-Path -Leaf $archive
    if ((Get-Content -LiteralPath $shaPath -Raw).Trim() -cne "$actual  $name") { throw 'The ZIP does not match SHA256SUMS.txt' }
}
$project = Join-Path ([IO.Path]::GetTempPath()) ('StoryPlayer MIT consumer ' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($project)
[IO.Compression.ZipFile]::ExtractToDirectory($archive,$project)
$config = @'
config_version=5
[application]
config/name="StoryPlayer Package Consumer"
run/main_scene="res://examples/minimal/host.tscn"
config/features=PackedStringArray("4.8","Mobile")
[rendering]
renderer/rendering_method="mobile"
renderer/rendering_method.mobile="mobile"
'@
[IO.File]::WriteAllText((Join-Path $project 'project.godot'),$config, (New-Object Text.UTF8Encoding($false)))
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'test_packaged_host.gd') -Destination (Join-Path $project 'consumer_test.gd')
function Invoke-Phase([string]$Name,[string[]]$GodotArgs,[string]$Expected) {
    $log = Join-Path $project "$Name.log"
    & $Godot --path $project @GodotArgs *> $log
    $code = $LASTEXITCODE
    $content = Get-Content -LiteralPath $log
    $content | Select-String 'Godot Engine|Forward Mobile|MIT package host|ERROR'
    if ($code -or ($content -match 'ERROR|Parse Error') -or ($Expected -and -not ($content -match $Expected))) {
        throw "$Name did not pass; see $log"
    }
}
Invoke-Phase 'import' @('--headless','--import') ''
Invoke-Phase 'headless-host' @('--headless','--quit-after','900','--script','res://consumer_test.gd') 'MIT package host: .* / 0 failures'
if (-not $HeadlessOnly) {
    Invoke-Phase 'visual-launch' @('--quit-after','60') 'Forward Mobile'
    Invoke-Phase 'visual-host' @('--quit-after','900','--script','res://consumer_test.gd') 'MIT package host: .* / 0 failures'
}
"Fresh archive consumer: $project"
