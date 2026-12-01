extends CareerScreen
## End of a season: record and kicking line, Glory Cash, and (from age 30)
## what aging is about to take unless preserved. Continue -> the stage's next
## step (recruiting update, offseason, draft day or contract review).


## Training music, with the season_end stinger over it on arrival (not after
## a title: championship_win, started at the final whistle, plays on).
func _play_music() -> void:
	AudioManager.play_music(&"training")
	if not (str(career.data.postseason.get("status", "")) in ["champion", "bowl_won"]):
		AudioManager.play_music(&"season_end")

func _build(col: VBoxContainer) -> void:
	var c := career.data
	col.add_child(UiKit.title_block("SEASON %d COMPLETE" % c.season))
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", UiTokens.GAP)
	team_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	team_row.add_child(TeamLogos.view(c.team, TeamLogos.SIZE_CARD, c.stage))
	var team_l := UiKit.label("%s  -  %s" % [career.class_year(), CareerScreen.team_name(c.team)], 28, UiKit.MUTED)
	team_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_row.add_child(team_l)
	col.add_child(team_row)
	var list := UiKit.scroll_list(col)
	list.add_child(UiKit.stat_row("Record", "%d-%d%s" % [int(c.record["w"]), int(c.record["l"]),
		("-%d" % int(c.record["t"])) if int(c.record["t"]) > 0 else ""], UiKit.ACCENT))
	var post := Postseason.summary_text(c.postseason)
	if post != "":
		var ps := c.postseason
		var rec := " (%d-%d)" % [int(ps.get("w", 0)), int(ps.get("l", 0))] if not (ps.get("games", []) as Array).is_empty() else ""
		list.add_child(UiKit.stat_row("Postseason", post + rec,
			UiKit.GOOD if str(ps.get("status", "")) in ["champion", "bowl_won"] else UiKit.MUTED))
	_stat_rows(list, c.season_stats)
	# Pro awards this season (paid Glory Points when you continue).
	var awards := Progression.season_awards(c, career.tuning)
	if not awards.is_empty():
		list.add_child(UiKit.stat_row("Awards", "  ·  ".join(PackedStringArray(awards)), UiKit.GOOD, "medal"))
		list.add_child(UiKit.label("+%d Glory Points each." % roundi(career.tuning.glory_award), 22, UiKit.MUTED))
	var rec := CareerUi.record_events(c)
	if rec != null:
		list.add_child(rec)
		career.save()
	if Reputation.is_dismissed(c):
		list.add_child(UiKit.label(Reputation.dismissed_text(c), 26, UiKit.BAD))
	if Progression.is_poor_season(c, career.tuning):
		list.add_child(UiKit.label("A rough season: field goal percentage under %d%%. Another one or two like it "
			% roundi(career.tuning.poor_fg_pct * 100.0) + "and your options start to dry up.", 24, UiKit.BAD))
	_aging_rows(list)
	ledger(list, c)
	var b := UiKit.button(_next_text(), func() -> void:
		career.end_season()
		go_to_current(), UiKit.PRIMARY)
	col.add_child(b)
	if not OS.has_feature("mobile"):
		b.grab_focus.call_deferred()


## The season's Income & Expenses (Lifestyle.season_end): pro salary,
## investment income, upkeep and staff, one line each, and the net.
static func ledger(list: VBoxContainer, c: CareerData) -> void:
	var rep: Dictionary = Lifestyle.state(c)["report"]
	var lines: Array = rep.get("lines", []) if rep.get("lines") is Array else []
	if int(rep.get("season", -1)) != c.season or lines.is_empty():
		return
	list.add_child(UiKit.section("INCOME & EXPENSES"))
	var net := 0
	for r in lines:
		list.add_child(CareerUi.ledger_row(r))
		net += int(r.get("gc", 0))
	list.add_child(UiKit.stat_row("Net", "%+d GC" % net, UiKit.GOOD if net >= 0 else UiKit.BAD, "money"))


func _next_text() -> String:
	match career.data.stage:
		CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO:
			return "Recruiting Update"
		CareerData.STAGE_COLLEGE:
			return "Draft Day" if career.data.season_in_stage >= career.tuning.college_seasons \
				or Reputation.is_dismissed(career.data) else "Start Offseason"
		CareerData.STAGE_PRO:
			return "Contract Review"
	return "Continue"


static func _stat_rows(list: VBoxContainer, s: Dictionary) -> void:
	list.add_child(UiKit.stat_row("Field goals", "%d / %d" % [int(s.get("fg_made", 0)), int(s.get("fg_att", 0))]))
	list.add_child(UiKit.stat_row("Extra points", "%d / %d" % [int(s.get("pat_made", 0)), int(s.get("pat_att", 0))]))
	list.add_child(UiKit.stat_row("Longest field goal",
		("%d yd" % int(s.get("long", 0))) if int(s.get("long", 0)) > 0 else "-"))
	list.add_child(UiKit.stat_row("Game winners", str(int(s.get("game_winners", 0)))))
	list.add_child(UiKit.stat_row("Points", str(int(s.get("points", 0)))))



## From age 30: each attribute's decline when you continue (or Preserved).
func _aging_rows(list: VBoxContainer) -> void:
	var c := career.data
	var t := career.tuning
	list.add_child(UiKit.stat_row("Glory Cash this season", "%d earned  ·  %d to spend" % [c.gc_season, c.glory_cash],
		UiKit.ACCENT, "glory_cash"))
	var fg := int(c.social.get("season_gain", 0))
	list.add_child(UiKit.stat_row("Followers this season", "%s%s  ·  %s total" % ["+" if fg >= 0 else "-",
		Followers.short(absi(fg)), Followers.short(c.followers)], UiKit.group_color("personality"), "social"))
	var pay := Savings.season_net(c, t)
	if pay > 0:
		list.add_child(UiKit.stat_row("Pay after taxes and agent", "+%s  ·  %s saved" % [Savings.text(pay),
			Savings.text(c.savings + pay)], UiKit.GOOD, "money"))
	elif c.savings > 0:
		list.add_child(UiKit.stat_row("Savings", Savings.text(c.savings), UiKit.GOOD, "money"))
	var bw := Bench.season_weeks(c)
	if bw > 0:
		list.add_child(UiKit.stat_row("Benched", "%d week%s" % [bw, "" if bw == 1 else "s"], UiKit.BAD, "whistle"))
	if not Aging.active(c, t):
		return
	list.add_child(UiKit.section("AGING (AGE %d)" % c.age, UiKit.WARN))
	var any := false
	for s in Aging.STATS:
		var name := str(CareerData.STAT_NAMES[s]).replace("Kicking ", "")
		if Aging.maintained(c, s):
			list.add_child(UiKit.stat_row(name, "Preserved", UiKit.GOOD, "check"))
		elif Aging.decline(c, s, t) > 0.0:
			any = true
			list.add_child(UiKit.stat_row(name, "-%.1f when you continue" % Aging.decline(c, s, t), UiKit.BAD, s))
	if any:
		list.add_child(UiKit.button("Preserve in Skills", Screens.go.bind(Screens.CAREER_SKILLS), UiKit.SECONDARY, "skill"))
