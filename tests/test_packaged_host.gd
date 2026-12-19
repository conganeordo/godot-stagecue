extends SceneTree

const HOST := preload("res://examples/minimal/host.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _host_ready(host: Variant, message: String) -> void:
	check(not host.controls_locked and host.controls.visible and not host.player.visible, message)
	check(host.open_button.has_focus(), "Host can take keyboard input again")

func _run() -> void:
	var host: Variant = HOST.instantiate()
	root.add_child(host)
	await process_frame
	var player: NovelPlayer = host.player
	var outcomes: Array[String] = []
	player.finished.connect(func(result: Dictionary) -> void: outcomes.append(str(result.route)))
	_host_ready(host,"Starts in the host")
	for i in 2:
		host.open_button.pressed.emit()
		check(host.controls_locked and not host.controls.visible and player.visible,"Packaged scene starts and owns input")
		player.presentation.words.visible_characters = -1
		player.advance()
		await process_frame
		check(player.story.mode == "choice" and player.story.options.size() == 2,"Two visible branch choices")
		check(player.select_choice(i,player.current_choice_id()),"Same public selection contract accepts each branch")
		player.presentation.words.visible_characters = -1
		player.advance()
		await process_frame
		_host_ready(host,"Normal end restores host control")
		check(outcomes.size() == i+1,"Each run emits finished exactly once")
	check(outcomes == ["window","room"],"Both endings are distinct and reachable")
	check(host.play(),"Can reopen before cancellation test")
	var press := InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.pressed = true
	root.push_input(press,true)
	await process_frame
	_host_ready(host,"Escape cancellation restores host control")
	check(outcomes.size() == 2,"Cancellation is not a finish")
	check(not host.play("@stage 2\n? no -> missing"),"Compile/startup error returns false")
	await process_frame
	_host_ready(host,"Startup error restores host control")
	check(host.status.text.contains("无法播放"),"Host receives the diagnostic")
	check(host.play(),"The host can open a fresh session after a fault")
	await process_frame
	check(player.story.mode == "line","A deferred cleanup cannot stop a fresh session")
	host.queue_free()
	await process_frame
	print("MIT package host: %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)
