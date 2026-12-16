extends CareerScreen
## Draft Day (after the last college season) and Free Agency (after a cut or a
## release): drafted -> sign the rookie deal; undrafted -> training camp
## tryout or open tryout; free agency -> another tryout. Retiring is always an
## option when you don't have a contract.


## Draft day music (free agency keeps the training music).
func music_cue() -> StringName:
	return &"training" if str(career.data.draft_result.get("kind", "")) == "free_agency" else &"draft_day"


func _build(col: VBoxContainer) -> void:
	var c := career.data
	var d := c.draft_result
	var kind := str(d.get("kind", ""))
	var list: VBoxContainer
	if kind == "free_agency":
		col.add_child(UiKit.title_block("FREE AGENCY"))
		col.add_child(UiKit.label("Age %d  -  %s" % [c.age, d.get("why", "")], 26, UiKit.MUTED))
		list = UiKit.scroll_list(col)
		list.add_child(_face_row(c, c.team, c.stage, UiKit.label(
			"The %s will give you a look at an open tryout." % d.get("team_name", ""), 30)))
		_tryout_info(list, "free_agent")
		_poor_note(list)
		col.add_child(CareerUi.button_row([UiKit.button("Retire", _retire, UiKit.DANGER),
			UiKit.button("Try Out", _tryout, UiKit.PRIMARY)]))
		return
	col.add_child(UiKit.title_block("DRAFT DAY"))
	col.add_child(UiKit.label("%s  -  %d Glory Points  ·  %s" % [CareerScreen.team_name(c.team), roundi(c.glory_points),
		Progression.draft_tier_name(c.glory_points)], 26, UiKit.MUTED))
	list = UiKit.scroll_list(col)
	var team := TeamDatabase.team(str(d.get("team", "")))
	if d.get("dismissed", false):
		list.add_child(UiKit.label("Dismissed from the program: no team drafts you. Your way in is an open tryout.",
			26, UiKit.BAD))
	# Character on draft day (Reputation).
	var adj := float(d.get("character", 0.0))
	if str(d.get("character_state", "")) == "concerns":
		list.add_child(UiKit.stat_row("Character concerns", "%d Glory Points" % roundi(adj), UiKit.BAD, "career"))
	elif str(d.get("character_state", "")) == "rebuilt":
		list.add_child(UiKit.stat_row("Rebuilt reputation", "no character penalty" if adj == 0.0
			else "%+d Glory Points" % roundi(adj), UiKit.GOOD, "career"))
	match kind:
		"drafted":
			# Drafted: the portrait already wears the new club's jersey.
			list.add_child(_face_row(c, team, CareerData.STAGE_PRO, _stripe_panel(team, "ROUND %d" % int(d["round"]),
				"The %s select %s!" % [team.get("name", ""), c.display_name()])))
			var k := Progression.contract(str(d["team"]), "drafted", int(d["round"]))
			k["salary"] = Followers.salary(c, int(k["salary"]), career.tuning)
			list.add_child(UiKit.stat_row("Rookie contract", "%d years" % int(k["years_left"]), UiKit.ACCENT))
			list.add_child(UiKit.stat_row("Salary", "%s / season" % Progression.money(int(k["salary"]))))
			col.add_child(UiKit.button("Sign Your Contract", func() -> void:
				career.sign_drafted()
				go_to_current(), UiKit.PRIMARY))
		"camp":
			list.add_child(_face_row(c, c.team, c.stage, _stripe_panel(team, "UNDRAFTED",
				"Seven rounds, no call. Then your phone rings: the %s " % team.get("name", "")
				+ "want you in training camp.")))
			_tryout_info(list, "camp")
			col.add_child(CareerUi.button_row([UiKit.button("Retire", _retire, UiKit.DANGER),
				UiKit.button("Go to Camp", _tryout, UiKit.PRIMARY)]))
		"unwanted":
			# No team is interested, so no team colors.
			list.add_child(_face_row(c, c.team, c.stage, _stripe_panel({}, "UNWANTED",
				"Seven rounds, no call, and no camp invite. No pro team "
				+ "is interested. Your playing days end after college.")))
			list.add_child(UiKit.stat_row("Undrafted free agents need", "%d Glory Points"
				% roundi(float(Progression.rules().get("draft", {}).get("udfa_min", 1000))), UiKit.MUTED))
			col.add_child(UiKit.button("Hang Up the Cleats", func() -> void:
				career.take_tryout()
				go_to_current(), UiKit.PRIMARY))
		_:
			list.add_child(_stripe_panel(team, "UNDRAFTED", "No team called. The %s are holding an open tryout."
				% team.get("name", "")))
			_tryout_info(list, "free_agent")
			col.add_child(CareerUi.button_row([UiKit.button("Retire", _retire, UiKit.DANGER),
				UiKit.button("Try Out", _tryout, UiKit.PRIMARY)]))
	list.add_child(UiKit.section("COLLEGE CAREER"))
	for h in career.data.history:
		if h.get("stage", "") == CareerData.STAGE_COLLEGE:
			var s: Dictionary = h.get("stats", {})
			list.add_child(UiKit.stat_row(str(h.get("year", "")),
				"FG %d/%d  long %d" % [int(s.get("fg_made", 0)), int(s.get("fg_att", 0)), int(s.get("long", 0))]))


func _tryout_info(list: VBoxContainer, purpose: String) -> void:
	var def: Dictionary = Progression.rules().get("tryouts", {}).get(purpose, {})
	var dist: Array = def.get("distances", [])
	list.add_child(UiKit.stat_row("Tryout", "make %d of %d" % [int(def.get("need", 3)), dist.size()], UiKit.ACCENT))
	list.add_child(UiKit.stat_row("Distances", "%s yd" % ", ".join(PackedStringArray(dist.map(func(x): return str(int(x)))))))


func _poor_note(list: VBoxContainer) -> void:
	var left := career.tuning.career_end_poor_streak - career.data.poor_streak
	if left <= 1:
		list.add_child(UiKit.label("This could be your last chance.", 26, UiKit.BAD))


## The player's portrait (KickerAvatar) in `team`'s jersey, beside `beside`.
static func _face_row(c: CareerData, team: Dictionary, level: String, beside: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = "FaceRow"
	h.add_theme_constant_override("separation", 16)
	var face := KickerAvatar.create(c.player.get("appearance", {}), team if not team.is_empty() else c.team,
		int(c.player.get("number", 0)), level, KickerAvatar.Framing.PORTRAIT, 136.0)
	face.name = "Avatar"
	h.add_child(face)
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(beside)
	return h


static func _stripe_panel(team: Dictionary, head: String, body: String) -> PanelContainer:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.visible = not (team.get("colors", []) as Array).is_empty()
	for col in team.get("colors", []):
		var r := ColorRect.new()
		r.color = Color.from_string(str(col), Color.GRAY)
		r.custom_minimum_size = Vector2(90, 10)
		h.add_child(r)
	v.add_child(h)
	v.add_child(UiKit.label(head, 44, UiKit.ACCENT))
	v.add_child(UiKit.label(body, 30))
	return p


func _tryout() -> void:
	career.take_tryout()
	go_to_current()


func _retire() -> void:
	UiKit.confirm(self, "RETIRE?", "Your career ends here and you'll see your career summary.", "Retire",
		func() -> void:
			career.retire("chose")
			go_to_current())
