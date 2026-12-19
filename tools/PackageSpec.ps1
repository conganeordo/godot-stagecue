function Assert-StoryPlayerFiles([string[]]$Files) {
    $pattern = '^(LICENSE|README\.md|examples/minimal/host\.(tscn|gd|gd\.uid)|addons/story_player/(LICENSE|story_player\.tscn|novel_presenter\.tscn|story_scene_presenter\.tscn|default_novel_toolbar\.tres|(runtime|language|presentation|stage|integration)/[a-z0-9_]+\.(gd|gd\.uid|gdshader|gdshader\.uid)))$'
    foreach ($file in $Files) {
        if ($file -cnotmatch $pattern) { throw "Unexpected distribution file: $file" }
    }
    foreach ($file in 'LICENSE','README.md','addons/story_player/LICENSE','addons/story_player/story_player.tscn','examples/minimal/host.tscn','examples/minimal/host.gd') {
        if ($Files -cnotcontains $file) { throw "Missing distribution file: $file" }
    }
    if ($Files.Count -ne (@($Files | Sort-Object -Unique)).Count) { throw 'Duplicate file path' }
}
