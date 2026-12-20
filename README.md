# StageCue

**舞台就绪，剧情开始。** StageCue 是 Godot 4.8 的模块化剧情播放器：负责对白、分支选择和舞台演出，不接管游戏的存档、选篇或逻辑。纯 GDScript，[MIT](LICENSE)。

> 第一次写剧情？跟着 **[stageScript 中文教程：最后一班渡船](docs/stagescript/)**，不用写 GDScript，从第一句台词做到两个结局和带立绘、音乐的演出。

## 快速开始

1. 将 [`addons/story_player/`](addons/story_player/) 复制到你的 Godot 项目，无需启用编辑器插件。
2. 将 [`story_player.tscn`](addons/story_player/story_player.tscn) 拖到宿主场景下，节点命名为 `StoryPlayer`。
3. 在父节点的脚本中开始播放：

```gdscript
func _ready() -> void:
    var story := NovelStoryBuilder.new()
    story.say("旁白", "天亮了。").end("morning")
    $StoryPlayer.start_builder(story, {"id": "intro"})
```

想先试玩？再复制 [`examples/minimal/`](examples/minimal/)，打开 [`host.tscn`](examples/minimal/host.tscn) 按 **F6**。它有两个分支，按 Esc 可返回宿主。

## 创作与扩展

- **stageScript / GDScript**：用 `start_content(text, info)` 播放 `.stage` 剧本（文件头 `@stage 2`），或用 `NovelStoryBuilder` 在 GDScript 中写剧本。两种写法共用同一播放器。
- **舞台演出**：支持多角色、立绘切换、聚光和转场。用 `NovelStoryFrontend` 换界面，用 `NovelPortraitAdapter` 接自己的动态立绘。
- **宿主接线**：监听 `finished(result)`、`exit_requested(reason)`、`playback_error(message)`，在结束、取消或出错时恢复宿主输入；启动接口返回 `false` 时也要恢复。需要存档时，由宿主保存 `export_snapshot()` 的结果。

## 构建与验证

在源码仓库根目录使用 PowerShell 7 和 Git：

```powershell
pwsh -File ./tools/Pack-StoryPlayer.ps1
pwsh -File ./tests/Test-Package.ps1 -Zip ./dist/StoryPlayer-Godot4.8-v0.1.0-mit.zip -Godot godot
```

StageCue 是项目名；现有 `story_player` 路径和 API 保持不变。[下载 v0.1.0 公开测试版](https://github.com/conganeordo/godot-stagecue/releases/tag/v0.1.0)。

每次 PR 会在 [GitHub Actions](https://github.com/conganeordo/godot-stagecue/actions/workflows/pr-validation.yml) 上用 Godot 4.8 无头运行三个教程剧本和最小宿主测试。可用 `pwsh -File ./tests/Test-PullRequest.ps1 -Godot godot` 本地复跑。
