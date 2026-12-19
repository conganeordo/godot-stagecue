extends SceneTree

const TUTORIAL := preload("res://docs/stagescript/tutorial.tscn")
var checks := 0
var failures := 0
var host: Variant
var player: NovelPlayer
var outcomes: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	host = TUTORIAL.instantiate()
	root.add_child(host)
	await process_frame
	player = host.get_node("StoryPlayer")
	player.finished.connect(func(result: Dictionary) -> void: outcomes.append(str(result.route)))
	check(not host.get("playing") and host.get("menu").visible, "The tutorial opens with chapter choices")
	for chapter in host.get("buttons").size():
		var source := FileAccess.get_file_as_string("res://docs/stagescript/" + str(host.CHAPTERS[chapter][1]))
		var first := NovelStoryValidator.validate_text(source)
		check(first.ok, "Chapter %d validates as published" % (chapter + 1))

	open_chapter(0)
	check(player.story.history.back().text == "最后一班渡船快开了。", "Chapter 1 opens on Lan's line")
	next_line()
	check(player.story.history.back().text == "窗外的雨还没停。", "Chapter 1 reaches the narrator")
	next_line()
	await process_frame
	check(outcomes == ["开场"] and host.get("menu").visible, "Chapter 1 ends once and returns to menu")

	for i in 2:
		open_chapter(1)
		next_line()
		check(player.story.mode == "choice" and player.story.options.size() == 2, "Chapter 2 shows two choices")
		check(player.select_choice(i, player.current_choice_id()), "Chapter 2 choice accepts act")
		next_line()
		await process_frame
	check(outcomes == ["开场", "上船", "留下"], "Chapter 2 has both documented and reachable endings")

	var file_name := "res://docs/stagescript/02-two-endings.stage"
	var edited := FileAccess.get_file_as_string(file_name).replace("有船票 = true", "有船票 = false")
	check(player.start_content(edited, {"id": "test.conditions"}), "Documented one-line edit still starts")
	next_line()
	check(player.story.options.size() == 1 and player.story.options[0][0] == "留在候船厅", "False condition hides only the boarding choice")
	player.stop()

	for i in 2:
		open_chapter(2)
		await create_timer(0.60).timeout
		check(player.stage.bg == "waiting_hall" and player.backdrop.texture != null, "Chapter 3 opens with registered hall texture")
		check(player.cast_stage.visual_for("lan") != null, "Chapter 3 opens with a portrait")
		check(player.stage.music == "night_water" and audio_active("night_water"), "Chapter 3 BGM stream runs")
		next_line()
		check(player.select_choice(i, player.current_choice_id()), "Chapter 3 choice accepts act")
		if i == 0:
			check(audio_active("bell"), "Boarding starts the non-looping bell")
			await create_timer(0.10).timeout
			check(player.backdrop.modulate.a > 0.0 and player.backdrop.modulate.a < 1.0, "The boarding transition actually blends mid-fade")
			await create_timer(0.48).timeout
			check(player.stage.bg == "ferry_deck" and player.backdrop.texture.resource_path.ends_with("deck.svg"), "Boarding fades to the deck and shows the deck texture")
			check(player.cast_stage.visual_for("lan") != null, "Lan remains on the deck")
		else:
			await create_timer(0.30).timeout
			check(player.stage.bg == "waiting_hall" and player.cast_stage.visual_for("lan") == null and not audio_active("bell"), "Staying keeps the hall, removes Lan and does not ring")
		next_line()
		check(player.stage.music == "none", "Both routes request silence")
		await process_frame
	check(outcomes == ["开场", "上船", "留下", "上船", "留下"], "Chapter 3 both endings return to chapter selection")

	open_chapter(0)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await process_frame
	check(host.get("menu").visible and not host.get("playing"), "Esc returns to the chapter menu")

	var broken := _reports_bad_label()
	check(broken, "A misspelled label produces initial line/column")
	host.queue_free()
	await process_frame
	print("stageScript tutorial: %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _reports_bad_label() -> bool:
	var report := NovelStoryValidator.validate_text("@stage 2\n? 去甲板 -> 不存在")
	for issue: Dictionary in report.diagnostics:
		if issue.code == "jump.unknown" and issue.line == 2 and issue.column >= 1:
			return true
	return false

func open_chapter(index: int) -> void:
	host.get("buttons")[index].pressed.emit()
	check(host.get("playing") and player.visible and player.story != null, "Chapter opens through its actual button")

func next_line() -> void:
	player.presentation.words.visible_characters = -1
	player.advance()

func audio_active(id: String) -> bool:
	for node: Node in player.sound.get_children():
		if node is AudioStreamPlayer and node.playing and node.stream is AudioStreamWAV:
			if (id == "bell") == (node.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED):
				return true
	return false

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
