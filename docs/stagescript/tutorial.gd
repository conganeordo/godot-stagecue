extends Control
## Shared host for the three tutorial chapters; not part of the addon.

const CHAPTERS := [
	["第一章 · 写出第一句", "01-first-line.stage"],
	["第二章 · 写出两个结局", "02-two-endings.stage"],
	["第三章 · 把故事放上舞台", "03-on-stage.stage"],
]
const FOLDER := "res://docs/stagescript/"
@onready var player: NovelPlayer = $StoryPlayer
var menu: CenterContainer
var status: Label
var buttons: Array[Button] = []
var playing := false
var generation := 0

func _ready() -> void:
	var default_font := SystemFont.new()
	default_font.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	theme = Theme.new()
	theme.default_font = default_font
	theme.default_font_size = 18
	var fill := ColorRect.new()
	fill.color = Color("#102330")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	move_child(fill, 0)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu = CenterContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 320
	rows.add_theme_constant_override("separation", 12)
	menu.add_child(rows)
	var title := Label.new()
	title.text = "最后一班渡船"
	title.add_theme_font_size_override("font_size", 29)
	rows.add_child(title)
	for i in CHAPTERS.size():
		var button := Button.new()
		button.custom_minimum_size.y = 46
		button.text = CHAPTERS[i][0]
		button.pressed.connect(play_chapter.bind(i))
		rows.add_child(button)
		buttons.append(button)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "选择一章开始。Esc 可返回。"
	rows.add_child(status)
	buttons[0].grab_focus()
	player.set_presentation(NovelPlayer.PURE_MODE)
	player.setup_assets({
		"waiting_hall": {"texture": preload("res://docs/stagescript/art/hall.svg")},
		"ferry_deck": {"texture": preload("res://docs/stagescript/art/deck.svg")},
		"lan_portrait": {"texture": preload("res://docs/stagescript/art/lan.svg")},
	})
	player.configure_audio({"night_water": _tone(true)}, {"ferry_bell": _tone(false)})
	player.finished.connect(func(result: Dictionary) -> void: _return_to_menu("本章结束：" + str(result.route)))
	player.exit_requested.connect(func(_reason: String) -> void: _return_to_menu("已返回，任选一章重播。"))
	player.playback_error.connect(func(message: String) -> void: _return_to_menu(message))
	player.hide()

func play_chapter(index: int) -> bool:
	if playing or index < 0 or index >= CHAPTERS.size():
		return false
	var path := FOLDER + str(CHAPTERS[index][1])
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		status.text = "读不到 " + str(CHAPTERS[index][1]) + "。请检查文件名和所在文件夹。"
		return false
	generation += 1
	playing = true
	menu.hide()
	player.show()
	var ok := player.start_content(file.get_as_text(), {"id": str(CHAPTERS[index][1]), "skip_policy": "disabled"})
	if not ok and playing:
		_return_to_menu("无法开始。请检查脚本与 Godot 的输出面板。")
	return ok

func _return_to_menu(message: String) -> void:
	if not playing:
		return
	playing = false
	player.hide()
	menu.show()
	status.text = message
	buttons[0].grab_focus()
	_cleanup.call_deferred(generation)

func _cleanup(previous: int) -> void:
	if previous == generation and not playing:
		player.stop()

# Original synthesized placeholders: a seamless two-tone bed and a short bell.
func _tone(looped: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var duration := 2.0 if looped else 0.65
	var samples := int(duration * stream.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in samples:
		var t := float(i) / stream.mix_rate
		var sample: float
		if looped:
			sample = sin(TAU * 110.0 * t) * 0.17 + sin(TAU * 165.0 * t) * (0.08 + 0.05 * cos(TAU * 0.5 * t))
		else:
			sample = (sin(TAU * 660.0 * t) + 0.36 * sin(TAU * 990.0 * t)) * (1.0 - exp(-t * 90.0)) * exp(-t * 8.0) * (1.0 - t / duration) * 0.45
		pcm.encode_s16(i * 2, roundi(sample * 32767.0))
	stream.data = pcm
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples
	return stream
