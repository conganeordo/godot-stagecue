extends SceneTree

const OFFER := """@stage 2
set pass_ok = true
::counter
* 上车 -> board if pass_ok
? 等待 -> remain
::board
end boarded
::remain
end stayed
"""
const TWO := """@stage 2
? 继续 -> second
::second
? 结束 -> done
::done
end entered
"""
var checks := 0
var failures := 0
var p: NovelPlayer

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func _run() -> void:
	p = (load("res://addons/story_player/story_player.tscn") as PackedScene).instantiate()
	root.add_child(p)
	await process_frame
	var info := {"id":"trip","revision":"1","skip_policy":"finish_with_defaults"}
	check(p.start_content(OFFER,info) and p.story.mode == "choice","Starting playable choice succeeds")
	var stale_id := p.current_choice_id()
	var old_button := p.presentation.actions.get_child(0) as Button
	check(p.set_story_variable("pass_ok",false) and p.current_choice_id() != stale_id,"Host flag writes immediately refresh a used condition")
	check(p.story.options == [["等待","remain"]] and p.presentation.actions.get_child_count() == 1,"Built-in view is consistent with engine options")
	old_button.pressed.emit()
	check(p.story.mode == "choice" and not p.select_choice(0,stale_id),"Old UI button and batch cannot answer refreshed menu")
	check(p.skip() == "unavailable_default" and p.story.mode == "choice","Skip won't use the withdrawn default")
	var earlier_token := p.current_choice_id()
	var saved := p.export_snapshot()
	var roundtrip: Dictionary = JSON.parse_string(JSON.stringify(saved))
	var restored := p.restore_content(OFFER,info,roundtrip)
	if not restored or p.story.options != [["等待","remain"]]:
		print("Choice restore data ",roundtrip," expected content ",NovelStorySnapshot.expected(roundtrip,OFFER,NovelStorySnapshot.fingerprint(NovelStageScript.compile(OFFER)),info)," restored=",restored," observed=",p.story.options)
	check(restored and p.story.options == [["等待","remain"]],"Save and restore preserve refreshed eligibility")
	check(not p.select_choice(0,earlier_token) and p.select_choice(0,p.current_choice_id()) and p.last_result.route == "stayed","Restore creates a new choice ID; latest direct selection works")
	var only := OFFER.replace("? 等待 -> remain\n","")
	check(p.start_content(only,info),"Single option is initially viable")
	check(p.set_story_variable("pass_ok",false) and p.story.mode == "choice" and p.story.options.is_empty() and p.skip() == "choice_blocked","No available choices are recoverable, not implicitly answered")
	check(p.presentation.words.text.contains("没有可用选项"),"Built-in unavailable choice tells the user what happened")
	check(p.restore_content(only,info,p.export_snapshot()) and not p.story.choice_issue.is_empty(),"Blocked choice itself round-trips")
	check(p.set_story_variable("pass_ok",true) and p.story.options.size() == 1 and p.skip() == "finished" and p.last_result.route == "boarded","Restored blocked choice reopens safely")
	var view := NovelStoryFrontend.new()
	p.install_frontend(view)
	p.start_content(TWO)
	var first := p.current_choice_id()
	view.option_requested_for.emit(first,0)
	var second := p.current_choice_id()
	view.option_requested_for.emit(first,0)
	view.option_requested.emit(0)
	view.option_requested_for.emit(-1,0)
	check(p.story.mode == "choice" and second != first and p.last_result.is_empty(),"Repeated first-group and legacy untagged events cannot answer second group")
	var replacement := NovelStoryFrontend.new()
	p.install_frontend(replacement)
	view.option_requested_for.emit(p.current_choice_id(),0)
	replacement.option_requested_for.emit(second,0)
	check(p.story.mode == "choice","Front end replacement also rejects stale senders and tokens")
	replacement.option_requested_for.emit(p.current_choice_id(),0)
	check(p.last_result.route == "entered","Live tagged custom action completes the new group")
	p.install_frontend(null)

	var errors: Array[String] = []
	p.playback_error.connect(func(msg: String) -> void: errors.append(msg))
	check(not p.start_content("@stage 2\nif no_var -> end_here\n::end_here\nend bad") and p.story.mode == "failed" and errors.back().contains("Line 2:4"),"Synchronous evaluation failure returns false alongside its diagnostic")
	check(p.start_content("@stage 2\nN: ok\nif no_var -> end_here\n::end_here\nend bad"),"A real first line starts successfully")
	p.presentation.words.visible_characters = -1
	p.advance()
	check(p.story.mode == "failed" and errors.back().contains("Line 3:4"),"Later errors still go through playback_error")
	var handoff := NovelStoryBuilder.new()
	handoff.native_step("handoff",func(player: NovelPlayer,_ctx: Dictionary) -> void:
		player.start_content("@stage 2\nN: New client\nend fresh")
	)
	handoff.say("N","Old")
	check(not p.start_builder(handoff) and p.presentation.words.text == "New client" and p.story.mode == "line","Superseded startup returns false without killing replacement")

	var first_text := "@stage 2\nset keep = 3\n::counter\nA: 可以出发\nend v1"
	check(p.start_content(first_text,info),"Initial scripted version starts")
	var current := p.export_snapshot()
	check(current.version == 2 and current.checkpoint == "counter" and current.story_id == "trip","Envelope carries stable ID, revision and authored checkpoint")
	var comment := first_text.replace("::counter","   # only documentation\n::counter").replace("set keep = 3","set keep = ( 3 )")
	check(p.restore_content(comment,info,current) and p.story.mode == "line" and p.presentation.words.text == "可以出发","Same program and expression ignoring source locations restores")
	var legacy := current.duplicate(true)
	legacy.version = 1
	check(p.restore_content(first_text,info,legacy) and not p.restore_content(comment,info,legacy),"Old v1 files remain protected by exact source digest")
	var updated := "@stage 2\n::new_gate\nA: 新站台\nend new_end"
	var newer := {"id":"trip","revision":"2"}
	var active := p.story
	check(not p.restore_content(updated,newer,current) and p.story == active,"Changed semantic payload/revision cannot silently restore")
	var moved := {"called":false}
	var migrate := func(old: Dictionary,target: Dictionary) -> Dictionary:
		moved.called = old.checkpoint == "counter" and target.revision == "2" and target.labels.has("new_gate")
		return {"checkpoint":"new_gate","flags":{"credited":old.story.flags.keep}}
	check(p.restore_content(updated,newer,current,migrate) and moved.called and p.read_story_variable("credited") == 3,"Explicit migration maps old state onto the named new checkpoint")
	check(p.presentation.words.text == "新站台" and p.story.history.back().text == "新站台","Migrated checkpoint loads new line/history, not an old cursor")
	var recent := p.story
	var invalid := func(_old: Dictionary,_target: Dictionary) -> Dictionary: return {"checkpoint":"missing","flags":{}}
	check(not p.restore_content(updated,newer,current,invalid) and p.story == recent,"Invalid migration remains transactional")
	check(not p.restore_content(first_text,{"id":"other","revision":"1"},current),"A different story ID rejects an otherwise identical payload")
	p.stop()
	p.queue_free()
	await process_frame
	await process_frame
	print("Release safety audit: %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)
