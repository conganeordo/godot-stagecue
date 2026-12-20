#requires -Version 7.2
param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
$project = Join-Path ([IO.Path]::GetTempPath()) ('StageCue PR check ' + [guid]::NewGuid().ToString('N'))
$utf8 = [Text.UTF8Encoding]::new($false)
[void][IO.Directory]::CreateDirectory($project)

Push-Location $project
try {
    foreach ($directory in @('addons', 'docs', 'examples', 'tests')) {
        [void][IO.Directory]::CreateDirectory((Join-Path $project $directory))
    }
    Copy-Item -LiteralPath (Join-Path $repo 'addons/story_player') -Destination (Join-Path $project 'addons') -Recurse
    Copy-Item -LiteralPath (Join-Path $repo 'docs/stagescript') -Destination (Join-Path $project 'docs') -Recurse
    Copy-Item -LiteralPath (Join-Path $repo 'examples/minimal') -Destination (Join-Path $project 'examples') -Recurse
    foreach ($path in @('tests/test_stagescript_tutorial.gd', 'tests/test_packaged_host.gd')) {
        Copy-Item -LiteralPath (Join-Path $repo $path) -Destination (Join-Path $project 'tests')
    }

    $config = @'
config_version=5
[application]
config/name="StageCue PR check"
config/features=PackedStringArray("4.8", "Mobile")
[rendering]
renderer/rendering_method="mobile"
renderer/rendering_method.mobile="mobile"
'@
    [IO.File]::WriteAllText((Join-Path $project 'project.godot'), $config, $utf8)

    function Invoke-GodotPhase([string]$Phase, [string[]]$Arguments, [string]$Expected = '') {
        $log = Join-Path $project "$Phase.log"
        Write-Host "=== $Phase ==="
        & $Godot --headless --path $project @Arguments *> $log
        $exitCode = $LASTEXITCODE
        $lines = Get-Content -LiteralPath $log
        $lines | Write-Host
        if ($exitCode -ne 0 -or ($lines -match '^ERROR:|^SCRIPT ERROR:|^Parse Error:') -or
            ($Expected -and -not ($lines -match $Expected))) {
            throw "Godot $Phase failed (process exit $exitCode). See the phase output above."
        }
    }

    Invoke-GodotPhase 'import' @('--import')
    Invoke-GodotPhase 'stageScript tutorial' @('--max-fps', '120', '--quit-after', '1800', '--script', 'res://tests/test_stagescript_tutorial.gd') '^stageScript tutorial: [1-9][0-9]* checks / 0 failures$'
    Invoke-GodotPhase 'minimal host' @('--max-fps', '120', '--quit-after', '1800', '--script', 'res://tests/test_packaged_host.gd') '^MIT package host: [1-9][0-9]* checks / 0 failures$'
}
finally {
    Pop-Location
    # This fresh GUID-named fixture is the only directory this runner removes.
    $tmp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    $result = Resolve-Path -LiteralPath $project -ErrorAction SilentlyContinue
    if ($result -and [IO.Path]::GetDirectoryName($result.ProviderPath) -eq [IO.Path]::TrimEndingDirectorySeparator($tmp) -and
        [IO.Path]::GetFileName($result.ProviderPath) -cmatch '^StageCue PR check [0-9a-f]{32}$' -and
        -not ((Get-Item -LiteralPath $result.ProviderPath).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Remove-Item -LiteralPath $result.ProviderPath -Recurse -Force
    }
}
