extends SceneTree

var failures := 0
var checks := 0
const PROBE := """@story 1
say ["speaker","A story owned by the game."]
choice [[["Go", "end"]]]
:end
set ["seen",true]
end ["demo_result"]
"""

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(why)

func _run() -> void:
	var player := (load("res://addons/story_player/story_player.tscn") as PackedScene).instantiate() as NovelPlayer
	player.host_menu_entries = [{"id":"game_settings","label":"Game settings","icon":"theme"},{"id":"invalid code!","label":"No","icon":"theme"}]
	root.add_child(player)
	await process_frame
	check(player.chrome.cover == null and not player.chrome.session_active,"No default story or title")
	check(player.start_content(PROBE, {"id":"consumer", "title":"Injected", "synopsis":"Panel summary from host"}),"Starts injected content")
	check(player.chrome.registry.has("host_game_settings"),"Host command injected")
	check(not player.chrome.registry.has("host_invalid code!") and not player.chrome.registry.has("host_save"),"Invalid ID and absent default save")
	var forwarded: Array[String] = []
	player.host_action_requested.connect(func(id: String) -> void: forwarded.append(id))
	player._handle_action("host_not_registered")
	player._handle_action("host_game_settings")
	check(forwarded == ["game_settings"],"Only registered host action forwarded")
	player.advance()
	player.advance()
	check(player.story.mode == "choice", "Programmatic player advance stops at option")
	var state := player.export_snapshot()
	check(state.get("story",{}).get("mode") == "choice" and not state.has("chapter"),"Neutral snapshot, no demo chapter or filesystem")
	check(not player.restore_content(PROBE.replace("demo_result","different_result"),{"id":"consumer"},state),"Different story logic denied without replacing current state")
	check(player.story.mode == "choice","Rejecting restore leaves player intact")
	check(player.restore_content(PROBE,{"id":"consumer"},state) and player.story.mode == "choice","Restore neutral snapshot")
	var results: Array[Dictionary] = []
	player.finished.connect(func(value: Dictionary) -> void: results.append(value))
	player.set_presentation(player.PURE_MODE)
	check(player.chrome.primary_buttons().is_empty() and not player.chrome.overlay_open(),"Pure has no chrome/menu")
	player.select_choice(0)
	check(results.size() == 1 and results[0].route == "demo_result" and results[0].flags.get("seen"),"Host owns result")
	check(player.story.mode == "ended" and player.chrome.cover == null,"Core does not go to a particular screen")
	var image := Image.create_empty(8,12,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	player.setup_assets({"test":{"texture":ImageTexture.create_from_image(image)}})
	player.reduce_stage_motion = true
	var lines := [["show","lefty","test","left","lefty"],["show","righty","test","right","righty"],["say","lefty","Only addon and injected resources."],["end","cast"]]
	check(player.start_steps(lines),"Structured story compiled in the isolated addon")
	var cast := player.cast_stage
	var lefty := cast.visual_for("lefty")
	var righty := cast.visual_for("righty")
	check(lefty != null and righty != null,"Independent portraits using injected textures")
	check(is_equal_approx(lefty.get_parent().modulate.r,1.0) and righty.get_parent().modulate.r < 0.5,"Two portraits light independently")
	check(player.set_actor_light("lefty","off") and lefty.get_parent().modulate.r < 0.10,"Direct API lights out")
	var multi := player.export_snapshot()
	check(player.restore_steps(lines,{},multi) and cast.export_state() == multi.stage.cast,"Standalone multi-cast snapshot round trip")
	check(player.start_content(PROBE,{"skip_policy":"disabled"}) and player.skip() == "disabled","Isolated skip disabled for hosts and UI")
	var skip_probe := [["choice",[["No","no"],["Yes","done"]],"done"],["label","no"],["end","no"],["label","done"],["end","yes"]]
	check(player.start_steps(skip_probe,{"skip_policy":"finish_with_defaults"}) and player.skip() == "finished" and results.back().route == "yes","Isolated structured choice default resolves correctly")
	var audio := NovelAudio.make_wave([55,58,61,65],0.35,false)
	player.configure_audio({"score":audio},{},{"intro":audio})
	player.music_fade_seconds = 0.0
	var voiced := [["music","score"],["voice","intro"],["say","lefty","Host voice asset."],["end","done"]]
	check(player.start_steps(voiced) and player.sound.voice_active() and player.sound._music_id == "score","Independent addon accepts structured voice and score resources")
	player.set_playback_paused(true)
	check(player.sound._voice.stream_paused and player.skip() == "paused","Independent addon can pause its own voice and timeline")
	player.set_playback_paused(false)
	check(player.skip() == "finished" and not player.sound.voice_active(),"Independent addon cancels speech when skipping")
	var dark := Image.create_empty(8,12,false,Image.FORMAT_RGBA8)
	dark.fill(Color.DARK_SLATE_BLUE)
	player.setup_assets({"one":{"texture":ImageTexture.create_from_image(image)},"two":{"texture":ImageTexture.create_from_image(dark)}})
	player.reduce_stage_motion = false
	var transitions := [["bg","one"],["say","speaker","A"],["bg","two"],["say","speaker","B"],["bg","none"],["say","speaker","C"],["end","cast"]]
	check(player.start_steps(transitions) and player.backdrop.modulate.a == 1.0,"Independent addon opens the first backdrop without exposing a previous frame")
	player.presentation.words.visible_characters = -1
	player.advance()
	check(player._background._older.size() == 1,"Independent addon blends overlapping backgrounds")
	player.presentation.words.visible_characters = -1
	player.advance()
	check(player.backdrop.texture == null and player._background._older.is_empty(),"Independent addon clears a moving backdrop without stale layers")
	var lint := NovelStoryValidator.validate_steps([["bg","placeholder"],["goto","unknown"]],{"assets":{"backgrounds":["room"]}})
	check(not lint.ok and lint.counts.error == 1 and lint.counts.warning == 1,"Independent author validation needs no demo resources")
	check(lint.diagnostics[0].path == "steps[1][1]","Standalone lint returns original structured path")
	const INDEPENDENT_STAGE := "@stage 2\nset 持票 = true\n澪: 出发。\n* 上车 -> 结尾 if 持票 and (2 > 1)\n::结尾\nend 已到站"
	check(NovelStoryValidator.validate_text(INDEPENDENT_STAGE,{"skip_policy":"finish_with_defaults"}).ok,"stageScript 2 author lint from isolated addon")
	check(player.start_content(INDEPENDENT_STAGE,{"skip_policy":"finish_with_defaults"}) and player.skip() == "finished" and results.back().route == "已到站","stageScript 2 runs from isolated addon and same skip engine")
	var frontend := NovelStoryFrontend.new()
	check(player.install_frontend(frontend) and not player.chrome.visible,"Addon-only project installs a neutral custom frontend")
	var book := NovelStoryBuilder.new()
	book.native_step("trusted",func(p: NovelPlayer,ctx: Dictionary) -> void: p.set_story_variable("got_ticket",true,ctx.epoch))
	book.say("N","From builder.")
	book.choose([NovelStoryOption.to("Board","board").when(NovelBranchExpression.variable("got_ticket")).as_default()])
	book.label("board").end("native")
	check(player.start_builder(book,{"skip_policy":"finish_with_defaults"}) and player.read_story_variable("got_ticket"),"Addon-only native builder executes local trusted step")
	check(player.skip() == "finished" and results.back().route == "native","Addon-only native builder reaches its real default choice")
	var backdrop := PackedScene.new()
	var host_canvas := Control.new()
	check(backdrop.pack(host_canvas) == OK,"Outside host provides its own PackedScene")
	host_canvas.free()
	check(player.register_background_scene("host",backdrop),"Copied addon accepts trusted scene")
	var effects := NovelStoryBuilder.new().background("host").camera(1.15,0.02,0.0,0.2).rich_say("N","[color=#ffaa33]Visible[/color][pause=0.1] scene.").end("shown")
	player.reduce_stage_motion = true
	check(player.start_builder(effects) and player.director._scene_id == "host" and is_equal_approx(player.director.world.scale.x,1.15),"Addon-only host scene, rich text and reduced-motion camera")
	check(player.director._scene.mouse_filter == Control.MOUSE_FILTER_IGNORE,"Backdrop cannot steal UI input by default")
	check(FileAccess.file_exists("res://addons/story_player/LICENSE"),"Copied addon carries its own MIT notice")
	var v2_line := "@stage 2\n::point\nN: exact history\nend done"
	check(player.start_content(v2_line,{"id":"copy-stability"}),"Independent snapshot starts")
	var v2 := JSON.parse_string(JSON.stringify(player.export_snapshot())) as Dictionary
	check(player.restore_content(v2_line.replace("::point","# harmless comment\n::point"),{"id":"copy-stability"},v2),"Independent JSON snapshot is stable when only comments change")
	check(not player.restore_content(v2_line.replace("end done","end changed"),{"id":"copy-stability"},v2),"Independent restore denies changed branch logic")
	player.stop()
	player.queue_free()
	await process_frame
	await process_frame
	print("Standalone StoryPlayer: %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)