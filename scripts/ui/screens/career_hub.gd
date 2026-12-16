extends CareerScreen
## Career Hub: where every week starts and every quit comes back to.
## Glory Points, Glory Cash and the Overall at the top, then the player card
## (who, team and record, season kicking, then recruiting / GPA / followers
## chips), this week's game,
## the four stat groups, traits, recent results,
## and one big button that does the next thing (Play Week / Continue Week /
## Game Day / Restart Game / Results / Season Summary ...).


func _uses_brand() -> bool:
	return true


func _build(col: VBoxContainer) -> void:
	GameState.daily_refresh()  # a waiting Daily Challenge reward lands before the tiles show
	var c := career.data
	var t := career.tuning
	# Everything scrolls; only the action row stays put (thumb reach).
	var list := BrandUi.scroll_list(col)
	# Overall milestones pay Glory Points (Progression.overall_recruiting) before
	# the tiles show the total; the banner saying so comes further down.
	Progression.overall_recruiting(c, career.tuning)
	# Glory Points, Glory Cash and the Overall: the top of the screen.
	list.add_child(_range_tiles())
	list.add_child(_header())

	# Benched / thin ice / suspended: the first thing you see (never a surprise).
	var bb := CareerUi.bench_banner_text(c, t, c.phase == CareerManager.PHASE_WEEK_START)
	if not bb.is_empty():
		list.add_child(BrandUi.banner("warning", bb["title"], bb["body"]))
	# Running on empty (Fatigue): rest this week, or lose attribute points.
	if Fatigue.warned(c):
		list.add_child(BrandUi.banner("warning", "Running on empty", CareerUi.fatigue_text(t)))
	# Next up, and where the career is heading.
	list.add_child(_next_card())
	if c.notice != "":
		list.add_child(BrandUi.banner("info", "Update", c.notice))
		c.notice = ""
	# Overall milestones paid Glory Points (paid above, before the tiles).
	if str(c.flags.get("overall_recruit_note", "")) != "":
		list.add_child(BrandUi.banner("info", "Glory Points", str(c.flags["overall_recruit_note"])))
		c.flags.erase("overall_recruit_note")
		career.save()
	# New stage scale: the Overall re-rates once (OverallRating.on_stage_change).
	if str(c.flags.get("overall_rerate", "")) != "":
		list.add_child(BrandUi.banner("info", "Overall", str(c.flags["overall_rerate"])))
		c.flags.erase("overall_rerate")
		career.save()

	if c.is_injured():
		list.add_child(BrandUi.banner("warning", "Injured", "%d week(s) left." % int(c.injury["weeks_left"])))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Brand.SPACE_3)
	grid.add_theme_constant_override("v_separation", Brand.SPACE_3)
	list.add_child(grid)
	var bars := {}
	for g in [CareerData.LIFE, CareerData.FOOTBALL, CareerData.PERSONALITY]:
		grid.add_child(_group_card(g, bars))
	grid.add_child(_traits_panel())
	_animate_bars(bars)

	list.add_child(BrandUi.section("Career"))
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	list.add_child(nav)
	var st := CareerRecords.this_season(c)
	for r in [["Skills", "%d Glory Cash to spend" % c.glory_cash, "", "trend", Screens.CAREER_SKILLS],
			["Shop", "Rides, homes, investments and staff", "%d owned" % Lifestyle.owned_items(c).size()
				if not Lifestyle.owned_items(c).is_empty() else "", "money", Screens.CAREER_SHOP],
			["Kicking stats", "This season, career and records", "FG %d/%d" % [int(st["fg_made"]), int(st["fg_att"])],
				"football", Screens.CAREER_KICKING],
			["Recruiting", "Who's watching, offers", "", "school", Screens.CAREER_RECRUITING_BOARD],
			["Trophy Room", "Titles, honors and legacy", "%d/%d" % [Trophies.unique_count(c), Trophies.total()],
				"trophy", Screens.CAREER_TROPHIES],
			["Record book", "All-time records you can chase", "", "medal", Screens.CAREER_RECORDS],
			["Stats & traits", "Every attribute and trait", "", "star", Screens.CAREER_STATS],
			["People", "Coach, team, family and friends", "", "team", Screens.CAREER_PEOPLE]]:
		nav.add_child(_nav_row(r[0], r[1], r[2], r[3], r[4]))
	_league_rows(list)

	list.add_child(BrandUi.section("Recent results"))
	if c.recent_results.is_empty():
		list.add_child(BrandUi.text("No games yet.", "Caption"))
	for i in range(c.recent_results.size() - 1, -1, -1):
		list.add_child(_result_row(c.recent_results[i]))

	# Recent choices: every scenario answer, including the ones that only got a
	# toast, newest first; tap one to read what happened.
	if not c.choice_log.is_empty():
		list.add_child(BrandUi.section("Recent choices"))
		var shown := 0
		for i in range(c.choice_log.size() - 1, -1, -1):
			list.add_child(_choice_row(c.choice_log[i]))
			shown += 1
			if shown >= RECENT_CHOICES:
				break
		if c.choice_log.size() > RECENT_CHOICES:
			var more := BrandUi.button("All recent choices (%d)" % c.choice_log.size(), _all_choices, "secondary")
			list.add_child(more)

	var main := BrandUi.button(_main_text(), _main_action, "primary", "play")
	var menu := BrandUi.button("Menu", go_back, "secondary", "home")
	col.add_child(BrandUi.button_row([menu, main]))
	main.size_flags_stretch_ratio = 2.0
	if not OS.has_feature("mobile"):
		main.grab_focus.call_deferred()


## The player card: a team-color stripe, the player's portrait (KickerAvatar)
## beside who and when, the team (logo, name) and its record, this season's kicking line as a stat strip, then the player's
## status chips (_player_chips).
func _header() -> Control:
	var c := career.data
	var team_col := Color.from_string(str((c.team.get("colors", []) as Array).front() if not
		(c.team.get("colors", []) as Array).is_empty() else ""), Brand.GREY)
	var card := BrandUi.card("raised", team_col)
	var when := "Offseason" if c.week == 0 else "Week %d of %d" % [mini(c.week, career.regular_weeks()),
		career.regular_weeks()]
	if c.week > 0 and career.is_postseason():
		when = str(career.entry().get("round_name", "Postseason"))
	var top := HBoxContainer.new()
	top.name = "Identity"
	top.add_theme_constant_override("separation", Brand.SPACE_3)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.content.add_child(top)
	# The portrait is a button: tap it to edit the look.
	var face := KickerAvatar.for_career(c, KickerAvatar.Framing.PORTRAIT, 144.0)
	face.name = "Avatar"
	var face_b := Button.new()
	face_b.name = "EditLook"
	face_b.flat = true
	face_b.focus_mode = Control.FOCUS_NONE
	face_b.custom_minimum_size = face.custom_minimum_size
	face_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face_b.tooltip_text = "Edit Look"
	face_b.pressed.connect(func() -> void:
		UiKit.feedback(&"ui_tap")
		CareerAvatarScreen.edit_career())
	face_b.add_child(face)
	var pencil := UiIcons.rect("pencil", Brand.WHITE, 28)
	pencil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pencil.position = face.custom_minimum_size - Vector2(36, 42)
	face_b.add_child(pencil)
	top.add_child(face_b)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(who)
	var eyebrow := BrandUi.text("#%d  ·  %s  ·  Season %d  ·  %s  ·  %s" % [int(c.player.get("number", 0)),
		career.stage_name(), c.season, career.class_year(), when], "Eyebrow")
	eyebrow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(eyebrow)
	var name_l := BrandUi.text(c.display_name(), "Title")
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(name_l)
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", Brand.SPACE_3)
	team_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.content.add_child(team_row)
	var logo := TeamLogos.view(c.team, TeamLogos.SIZE_CARD, c.stage)
	logo.name = "TeamLogo"
	team_row.add_child(logo)
	var team_l := BrandUi.text(CareerScreen.team_name(c.team), "Subhead", Brand.GREY)
	team_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_row.add_child(team_l)
	var rec := BrandTheme.label(CareerRecords.record_text(c.record), "Heading")
	rec.add_theme_font_override("font", BrandTheme.font(Brand.FONT_NUMBER))
	team_row.add_child(rec)
	var st := CareerRecords.this_season(c)
	var strip: BrandStatStrip = load("res://scenes/ui/brand/stat_strip.tscn").instantiate()
	card.content.add_child(strip)
	strip.set_cells([["FG", "%d/%d" % [int(st["fg_made"]), int(st["fg_att"])]], ["FG%", CareerRecords.pct_text(st)],
		["XP", "%d/%d" % [int(st["pat_made"]), int(st["pat_att"])]],
		["Long", str(int(st["long"])) if int(st["long"]) > 0 else "-"], ["Pts", str(int(st["points"]))]])
	card.content.add_child(_player_chips())
	return card


## The top row: Glory Points (the key number: the career's one points total),
## Glory Cash and the Overall. Both currencies get their emblem beside the number and read
## 12.3K / 1.2M from 10,000 up (BrandStatTile). (FG and kickoff range: the
## range strip on Skills and Stats, and the Game Day Outlook.)
func _range_tiles() -> HBoxContainer:
	var c := career.data
	var t := career.tuning
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Brand.SPACE_3)
	var tiles: Array = [_tile("Glory Points", c.glory_points, "", "", true),
		_tile("Glory Cash", float(c.glory_cash), "", ""),
		_tile("Overall", float(OverallRating.display(c, t)), "", "")]
	# Sized for big totals from the start (the widest the currencies ever read:
	# 9,999 then 88.8K / 888K / 8.8M), all three the same: the row never shifts
	# as the totals grow.
	for tile in tiles:
		tile.fit_samples = PackedStringArray(["9,999", "88.8K", "888K", "8.8M"])
		tile.fit_coin_room = true
		tile.group = tiles
		row.add_child(tile)
	return row


func _tile(caption: String, value: float, unit: String, note: String, highlight := false) -> BrandStatTile:
	var tile: BrandStatTile = load("res://scenes/ui/brand/stat_tile.tscn").instantiate()
	tile.caption = caption
	tile.value = value
	tile.unit = unit
	tile.delta = note
	tile.highlight = highlight
	return tile


## A stat group: its name, then each stat as a bar.
func _group_card(group: String, bars: Dictionary) -> BrandCard:
	var card := BrandUi.card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.content.add_theme_constant_override("separation", Brand.SPACE_3)
	card.content.add_child(BrandTheme.label(str(CareerData.GROUP_NAMES[group]), "Eyebrow", Brand.WHITE))
	for k in CareerData.GROUP_KEYS[group]:
		var b: BrandBar = load("res://scenes/ui/brand/progress_bar.tscn").instantiate()
		b.title = str(CareerData.STAT_NAMES[k]).replace("Kicking ", "")
		b.value = career.data.stat(k)
		bars[k] = b
		card.content.add_child(b)
	return card


## Bars glide from what the Hub showed last time (UI memory only).
func _animate_bars(bars: Dictionary) -> void:
	var seen: Dictionary = CareerUi.last_seen.get(_seen_key(), {})
	for k in bars:
		var b: BrandBar = bars[k]
		if seen.has(k) and not is_equal_approx(float(seen[k]), career.data.stat(k)):
			b.value = float(seen[k])
			b.animate_to.call_deferred(career.data.stat(k))
	var now := {}
	for k in bars:
		now[k] = career.data.stat(k)
	CareerUi.last_seen = {_seen_key(): now}


func _seen_key() -> String:
	return "%d|%d" % [career.data.slot, career.data.created]


## League (League): standings with your place, your schedule, the divisions.
func _league_rows(list: VBoxContainer) -> void:
	var c := career.data
	if not League.valid(c.league, c.stage) or int(c.league.get("season", 0)) != c.season:
		return
	list.add_child(BrandUi.section("League"))
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	list.add_child(nav)
	var lg := c.league
	var p := League.player_index(c)
	var st := League.standings(lg)
	var div := League.div_of(lg, p)
	var place := League.division_order(lg, st, div).find(p) + 1
	var pic := League.picture_line(c)
	var r: Dictionary = st[p]
	var sub := "%s in the %s" % [League.ordinal(place), League.division_name(lg, div)]
	if int(r["w"]) + int(r["l"]) + int(r["t"]) == 0:
		sub = "The %s: no games yet" % League.division_name(lg, div)  # (no places before a game)
	nav.add_child(_nav_row("Standings", pic if pic != "" else sub, League.record_text(r), "trophy",
		Screens.CAREER_STANDINGS))
	nav.add_child(_nav_row("Schedule", "Every week, every team", "", "calendar", Screens.CAREER_SCHEDULE))
	nav.add_child(_nav_row("Divisions", "%s and who gets in" % League.conference_name(lg, League.conf_of(lg, p)),
		"", "flag", Screens.CAREER_DIVISIONS))


func _nav_row(title: String, sub: String, value: String, icon: String, path: String) -> BrandListRow:
	var r: BrandListRow = load("res://scenes/ui/brand/list_row.tscn").instantiate()
	r.title = title
	r.subtitle = sub
	r.value = value
	r.icon_name = icon
	r.pressed.connect(Screens.go.bind(path))
	return r


## Rows of "Recent choices" on the Hub (the rest behind "All recent choices").
const RECENT_CHOICES := 3


## A past choice (CareerData.choice_log entry): when, the scene, what you
## picked; tap to open what happened and what it changed.
func _choice_row(e: Dictionary) -> Control:
	var r: BrandListRow = load("res://scenes/ui/brand/list_row.tscn").instantiate()
	r.name = "ChoiceRow"
	r.title = str(e.get("label", ""))
	r.subtitle = "%s  %s" % [_choice_when(e), str(e.get("title", ""))]
	r.icon_name = "clipboard"
	r.pressed.connect(_open_choice.bind(e))
	return r


static func _choice_when(e: Dictionary) -> String:
	match str(e.get("phase", "")):
		CareerManager.PHASE_OFFSEASON:
			return "Offseason"
		CareerManager.PHASE_EPILOGUE:
			return "After the game"
	return "Wk %d" % int(e.get("week", 0))


## One past choice: the scene, your pick, the result text and the changes.
func _open_choice(e: Dictionary) -> void:
	if get_node_or_null("Modal") != null:
		return
	var v := UiKit.modal(self, str(e.get("label", "")))
	v.add_child(CareerUi.centered("%s  %s" % [_choice_when(e), str(e.get("title", ""))], 24, UiKit.MUTED))
	var r := UiKit.label(str(e.get("result", "")), 30)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(r)
	var out := {"applied": e.get("applied", {}), "relationships": e.get("rel", {}), "money": e.get("money", 0),
		"followers": e.get("followers", 0), "glory_cash": e.get("glory_cash", 0)}
	v.add_child(preload("res://scripts/ui/screens/career_scenario.gd").change_flow(career.data, out))
	var root := UiKit.modal_root(v)
	v.add_child(UiKit.primary("Close", func() -> void: root.queue_free(), "check"))


## Every choice kept (choice_log_size), newest first, in a scrolling popup.
func _all_choices() -> void:
	if get_node_or_null("Modal") != null:
		return
	var v := UiKit.modal(self, "Recent choices")
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 760
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	sc.add_child(list)
	var c := career.data
	for i in range(c.choice_log.size() - 1, -1, -1):
		var e: Dictionary = c.choice_log[i]
		list.add_child(UiKit.label("%s  %s" % [_choice_when(e), str(e.get("title", ""))], 22, UiKit.MUTED))
		list.add_child(UiKit.label(str(e.get("label", "")), 28, UiKit.TEXT, UiTokens.FONT_DISPLAY))
		list.add_child(UiKit.label(str(e.get("result", "")), 24))
	var root := UiKit.modal_root(v)
	v.add_child(UiKit.primary("Close", func() -> void: root.queue_free(), "check"))


## A result: W / L / T, the opponent's logo, the week and opponent (with the game line), the score.
func _result_row(r: Dictionary) -> BrandCard:
	var o := str(r.get("outcome", "T"))
	var card := BrandUi.card("card")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Brand.SPACE_3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.content.add_child(h)
	var badge := BrandUi.chip(o, {"W": "outline", "L": "red"}.get(o, "neutral"))
	badge.custom_minimum_size.x = 52
	h.add_child(badge)
	h.add_child(TeamLogos.view(CareerScreen.schedule_opponent(career.data, str(r.get("opponent", "")),
		str(r.get("opponent_id", ""))), TeamLogos.SIZE_ROW, career.data.stage))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mid)
	var ot := CareerManager.ot_tag(r)
	mid.add_child(BrandUi.text("Wk %d  %s%s" % [int(r.get("week", 0)), r.get("opponent", ""),
		("  " + ot) if ot != "" else ""], "BodyStrong"))
	if str(r.get("line", "")) != "":
		mid.add_child(BrandUi.text(str(r.get("line", "")), "Caption"))
	var score := BrandTheme.label("%d-%d" % [int(r.get("us", 0)), int(r.get("them", 0))], "Subhead",
		Brand.RED_HOT if o == "L" else Brand.WHITE)
	score.add_theme_font_override("font", BrandTheme.font(Brand.FONT_NUMBER))
	score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(score)
	return card


func go_back() -> void:
	career.save()
	Screens.go(Screens.CAREER)


## This week, only the game: home / away, how strong the opponent is, their
## logo, name and record, and their conference
## when the league knows it; or what's next outside the season.
func _next_card() -> BrandCard:
	var card := BrandUi.card("accent")
	var c := career.data
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Brand.SPACE_2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.content.add_child(head)
	var kicker := BrandTheme.label("", "Eyebrow")
	head.add_child(kicker)
	var big := BrandUi.text("", "Heading")
	if not career.in_season_loop():
		kicker.text = career.stage_name()
		big.text = "Decision time: see what's next."
	elif c.phase == CareerManager.PHASE_SEASON_END:
		kicker.text = "Season over"
		big.text = "Final record %d-%d" % [int(c.record["w"]), int(c.record["l"])]
		var post := Postseason.summary_text(c.postseason)
		if post != "":
			big.text += "\n" + post
	elif c.phase == CareerManager.PHASE_OFFSEASON:
		kicker.text = "Offseason"
		big.text = "Get ready for next season."
	elif career.is_bye():
		kicker.text = "This week"
		big.text = "Bye week: no game"
	else:
		var e := career.entry()
		var opp: Dictionary = e.get("opponent", {})
		var home: bool = e.get("home", true)
		kicker.text = "This week"
		if career.is_postseason():
			kicker.text = "%s  ·  %s" % [str(e.get("round_name", "Postseason")),
				"For the title" if e.get("final", false) else "Win or go home"]
			kicker.add_theme_color_override("font_color", Brand.RED_HOT)
		head.add_child(BrandUi.chip("Home" if home else "Away", "outline"))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(sp)
		head.add_child(BrandUi.chip(CareerScreen.strength_word(float(opp.get("strength", 50))), "neutral"))
		var vs := HBoxContainer.new()
		vs.add_theme_constant_override("separation", Brand.SPACE_3)
		vs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var opp_logo := TeamLogos.view(opp, TeamLogos.SIZE_CARD, c.stage)
		opp_logo.name = "OpponentLogo"
		vs.add_child(opp_logo)
		var at := BrandTheme.label("vs" if home else "at", "Subhead", Brand.GREY)
		at.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vs.add_child(at)
		big.text = CareerScreen.team_name(opp)
		big.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		big.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vs.add_child(big)
		var info := _opponent_info(opp)
		if info["record"] != "":
			var orec := BrandTheme.label(info["record"], "Heading")
			orec.name = "OpponentRecord"
			orec.add_theme_font_override("font", BrandTheme.font(Brand.FONT_NUMBER))
			orec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			vs.add_child(orec)
		card.content.add_child(vs)
		var wx := WeatherRoll.game_line(c, e, career.tuning)
		if wx != "":
			var wl := BrandUi.text(wx, "Body")
			wl.name = "WeatherLine"
			card.content.add_child(wl)
		if info["conference"] != "":
			card.content.add_child(BrandUi.text(info["conference"], "Caption", Brand.GREY))
		var pl := League.picture_line(c)
		if pl != "" and not career.is_postseason():
			card.content.add_child(BrandUi.text(pl, "Caption", Brand.GREY))
		return card
	card.content.add_child(big)
	return card


## The opponent's record and conference from this season's league:
## {"record": "4-1", "conference": "Great Lakes Conference"}; "" when the
## league doesn't know them (no league, or a team from outside it).
func _opponent_info(opp: Dictionary) -> Dictionary:
	return CareerScreen.opponent_info(career.data, opp)


## The player's status chips (they wrap on narrow screens; a long one wraps
## its own text): Recruiting (high school and JUCO, the transfer window; taps
## through to the Recruiting board), GPA and Followers first, then draft
## stock / contract, savings and reputation, depending on the stage.
func _player_chips() -> HFlowContainer:
	var c := career.data
	var f := BrandUi.chip_flow()
	f.name = "PlayerChips"
	var t := career.tuning
	match c.stage:
		CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO:
			f.add_child(_tap_chip(BrandUi.chip("%d Glory Points  ·  %s" % [roundi(c.glory_points),
				CareerScreen.recruit_word(c)], "neutral", "school"), Screens.CAREER_RECRUITING_BOARD))
			f.add_child(BrandUi.chip("GPA %.2f" % c.gpa, "neutral"))
			f.add_child(_followers_chip())
			if c.offers.size() > 0:
				f.add_child(BrandUi.chip("%d offer%s" % [c.offers.size(), "" if c.offers.size() == 1 else "s"], "red"))
		CareerData.STAGE_COLLEGE:
			f.add_child(BrandUi.chip("%d Glory Points  ·  %s" % [roundi(c.glory_points), CareerScreen.draft_word(c)],
				"neutral", "trend"))
			var bad_gpa := c.gpa < t.college_min_gpa
			f.add_child(BrandUi.chip("GPA %.2f%s" % [c.gpa, "  ineligible" if bad_gpa else ""], "red" if bad_gpa else "neutral"))
			f.add_child(_followers_chip())
		CareerData.STAGE_PRO:
			f.add_child(BrandUi.chip("%s  ·  %d yr left" % [Progression.money(int(c.contract.get("salary", 0))),
				int(c.contract.get("years_left", 0))], "neutral", "money"))
			f.add_child(BrandUi.chip("%d Glory Points  ·  %s" % [roundi(c.glory_points),
				CareerScreen.hall_word(c, t)], "neutral", "cup"))
			f.add_child(BrandUi.chip("Standing: %s" % CareerScreen.standing_word(
				c.retention_score if c.season_in_stage > 1 else 50.0, t), "outline"))
			f.add_child(_followers_chip())
		_:
			f.add_child(_followers_chip())
	if Reputation.is_dismissed(c):
		f.add_child(BrandUi.chip("Dismissed at season end", "red", "warning"))
	else:
		match Reputation.state(c):
			"concerns":
				f.add_child(BrandUi.chip("Character concerns", "red", "warning"))
			"rebuilt":
				f.add_child(BrandUi.chip("Rebuilt reputation", "outline", "check"))
	return f


func _followers_chip() -> BrandChip:
	var c := career.data
	return BrandUi.chip("%s followers  ·  %s" % [Followers.short(c.followers),
		Followers.tier_name(Followers.tier(c, career.tuning))], "neutral", "team")


## A chip that opens `path`: the chip (with a chevron) under a flat button
## as tall as a tap target, so the row stays compact but easy to hit.
func _tap_chip(chip: BrandChip, path: String) -> Control:
	chip.trailing_icon = "next"
	var wrap := MarginContainer.new()
	wrap.name = "TapChip"
	wrap.custom_minimum_size.y = UiTokens.TAP_MIN
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Long text: the chip becomes a full-width block that wraps (BrandChip.LONG).
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL if chip.text.length() > BrandChip.LONG \
		else Control.SIZE_SHRINK_BEGIN
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_child(chip)
	var b := Button.new()
	b.name = "Open"
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = chip.text
	for st in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(UiTokens.TAP_MIN, UiTokens.TAP_MIN)
	b.button_down.connect(func() -> void: chip.modulate = Color(1, 1, 1, 0.7))
	b.button_up.connect(func() -> void: chip.modulate = Color.WHITE)
	b.pressed.connect(func() -> void:
		UiKit.feedback(&"ui_tap")
		Screens.go(path))
	wrap.add_child(b)
	return wrap


func _traits_panel() -> BrandCard:
	var card := BrandUi.card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.content.add_theme_constant_override("separation", Brand.SPACE_3)
	card.content.add_child(BrandTheme.label("Traits", "Eyebrow", Brand.WHITE))
	for id in career.data.traits:
		var td := CareerContent.trait_def(str(id))
		card.content.add_child(_trait_line("star", str(td.get("name", id)), true))
	# The closest locked trait, dimmed, so there's always something to chase.
	var next := _next_trait()
	if not next.is_empty():
		card.content.add_child(_trait_line("lock", str(next["text"]), false))
	elif career.data.traits.is_empty():
		card.content.add_child(BrandUi.text("None yet. Personality stats unlock them.", "Caption"))
	return card


static func _trait_line(icon: String, text: String, unlocked: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Brand.SPACE_2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := BrandIcons.rect(icon, Brand.WHITE if unlocked else Brand.GREY, 32)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var l := BrandUi.text(text, "BodyStrong" if unlocked else "Caption")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## The locked trait you're closest to: {"id", "text": "Captain: Leadership 35/60"}.
func _next_trait() -> Dictionary:
	var c := career.data
	var best := {}
	var best_p := -1.0
	for t in CareerContent.traits():
		if c.has_trait(str(t["id"])):
			continue
		var worst := 1.0
		var label := ""
		for cond in t.get("unlock", []):
			var k := str(cond.get("stat", ""))
			var need := float(cond.get("min", 0))
			var frac := c.stat(k) / maxf(need, 1.0)
			if frac < worst:
				worst = frac
				label = "%s %d/%d" % [str(CareerData.STAT_NAMES.get(k, k)).replace("Kicking ", ""),
					roundi(c.stat(k)), roundi(need)]
		if worst > best_p:
			best_p = worst
			best = {"id": t["id"], "text": "%s: %s" % [t.get("name", ""), label]}
	return best


func _main_text() -> String:
	match career.data.phase:
		CareerManager.PHASE_WEEK_START:
			if Bench.audition_due(career.data):
				return "Audition"
			return "Play Bye Week" if career.is_bye() else "Play Week"
		CareerManager.PHASE_SCENARIO:
			return "Continue Week"
		CareerManager.PHASE_OFFSEASON:
			return "Offseason"
		CareerManager.PHASE_OUTLOOK:
			return "Game Day"
		CareerManager.PHASE_GAME:
			return "Restart Game"
		CareerManager.PHASE_RESULTS:
			return "Week Results"
		CareerManager.PHASE_SEASON_END:
			return "Season Summary"
		CareerManager.PHASE_RECRUITING:
			return "Recruiting Update"
		CareerManager.PHASE_COLLEGE_CHOICE:
			return "Choose a College"
		CareerManager.PHASE_TRYOUT:
			return "Audition" if str(career.data.tryout.get("purpose", "")) == "job" else "Tryout"
		CareerManager.PHASE_DRAFT:
			return "Draft Day" if career.data.stage == CareerData.STAGE_COLLEGE else "Free Agency"
		CareerManager.PHASE_CONTRACT:
			return "Contract Review"
		CareerManager.PHASE_EPILOGUE:
			return "After the Game"
		CareerManager.PHASE_HALL:
			return "Hall of Fame Vote"
		CareerManager.PHASE_RETIRED:
			return "Career Summary"
	return "Continue"


func _main_action() -> void:
	if career.data.phase == CareerManager.PHASE_WEEK_START:
		career.begin_week()
	go_to_current()
