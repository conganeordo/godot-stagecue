extends Control
## A tiny host, not part of the addon. The game owns its input and navigation.

const EXAMPLE := """@stage 2
旁白：天亮了。你想先做什么？
? 推开窗 -> window
? 留在屋里 -> room
::window
旁白：你听见了街上的鸟鸣。
end window
::room
旁白：屋里还留着昨晚的暖意。
end room
"""

@onready var player: NovelPlayer = $StoryPlayer
@onready var controls: CenterContainer = $Controls
@onready var open_button: Button = $Controls/Column/Open
@onready var status: Label = $Controls/Column/Status
var controls_locked := false
var _generation := 0

func _ready() -> void:
	player.set_presentation(NovelPlayer.PURE_MODE)
	player.hide()
	open_button.pressed.connect(func() -> void: play())
	player.finished.connect(func(result: Dictionary) -> void: _return_to_host("结局：" + str(result.route)))
	player.exit_requested.connect(func(_reason: String) -> void: _return_to_host("已退出剧情"))
	player.playback_error.connect(func(message: String) -> void: _return_to_host("无法播放：" + message))
	open_button.grab_focus()

func play(source: String = EXAMPLE) -> bool:
	if controls_locked:
		return false
	_generation += 1
	controls_locked = true
	controls.hide()
	player.show()
	var started := player.start_content(source,{"id":"example.morning","skip_policy":"disabled"})
	if not started and controls_locked:
		_return_to_host("无法开始剧情")
	return started

func _return_to_host(message: String) -> void:
	if not controls_locked:
		return
	controls_locked = false
	player.hide()
	status.text = message
	controls.show()
	open_button.grab_focus()
	# A later start in this frame must not be stopped by the old session.
	_cleanup.call_deferred(_generation)

func _cleanup(retired: int) -> void:
	if retired == _generation and not controls_locked:
		player.stop()
