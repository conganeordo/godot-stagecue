param(
    [Parameter(Mandatory=$true)][string]$Godot
)
$ErrorActionPreference = 'Stop'
$source = Split-Path $PSScriptRoot -Parent
$target = Join-Path ([IO.Path]::GetTempPath()) ('story-player-consumer-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory((Join-Path $target 'addons'))
Copy-Item -LiteralPath (Join-Path $source 'addons/story_player') -Destination (Join-Path $target 'addons/story_player') -Recurse
Copy-Item -LiteralPath (Join-Path $source 'tests/test_standalone_player.gd') -Destination (Join-Path $target 'consumer_test.gd')
Copy-Item -LiteralPath (Join-Path $source 'tests/test_release_safety.gd') -Destination (Join-Path $target 'release_safety_test.gd')
[IO.File]::WriteAllText((Join-Path $target 'project.godot'), @'
config_version=5
[application]
config/name="Standalone StoryPlayer consumer"
config/features=PackedStringArray("4.8", "Mobile")
[rendering]
renderer/rendering_method="mobile"
renderer/rendering_method.mobile="mobile"
'@, (New-Object Text.UTF8Encoding($false)))
& $Godot --headless --path $target --import
if ($LASTEXITCODE -ne 0) {throw 'Isolated import failed'}
& $Godot --headless --path $target --script res://consumer_test.gd
if ($LASTEXITCODE -ne 0) {throw 'Isolated headless test failed'}
& $Godot --path $target --script res://consumer_test.gd
if ($LASTEXITCODE -ne 0) {throw 'Isolated Vulkan test failed'}
& $Godot --headless --path $target --script res://release_safety_test.gd
if ($LASTEXITCODE -ne 0) { throw 'Release safety test failed' }
"Isolated workspace: $target"
