extends CareerScreen
## Trophy Room (Hub → Trophy Room; also from the retired career summary).
## Four shelves (High School, College, Pro, Legacy) of trophy slots in a
## scrolling grid sized for a portrait phone. A slot: the trophy's image (a
## dark silhouette while locked), its name, a short "how to earn" while locked,
## and an "x2" / "x3" ... badge in the top-right corner for repeatable trophies
## won twice or more. League Champions shows its championship ring beside it.
## Tap a slot: the detail panel (description, times won, every season it was
## won: year, team, label, stat line; or the unlock hint).
## Debug builds: "Debug: Grant trophy" adds any trophy to this career.
## Display space comes from your primary home (Lifestyle.trophy_room): a small
## shelf, a trophy room (Upper Class Home) or the full room (Mansion, the only
## one that shows the x2 / x3 counts). Earned trophies past the space wait "In
## storage" (dimmed, still counted); Legacy and Pro trophies go on show first.
## Rules and data: Trophies. Images: TrophyArt.

## Two per row: names like "All-Conference" stay whole at the minimum text
## size on a portrait phone.
const COLUMNS := 2
const SLOT_IMAGE := 140.0
const DETAIL_IMAGE := 220.0

var _list: VBoxContainer
## The room's display (Lifestyle.trophy_room) and the earned trophies on show.
var _room: Dictionary = {}
var _shown: Dictionary = {}


func _uses_brand() -> bool:
	return true


func _build(col: VBoxContainer) -> void:
	col.add_child(BrandUi.header("Trophy Room", career.data.display_name()))
	_list = BrandUi.scroll_list(col)
	_fill()
	col.add_child(BrandUi.button_row([BrandUi.button("Back", go_back, "secondary", "back")]))


## Retired careers have no week to go back to: back to the career summary.
func go_back() -> void:
	if career.data.stage == CareerData.STAGE_RETIRED:
		Screens.go(career.screen_path())
	else:
		Screens.go(Screens.CAREER_HUB)


func _fill() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	var c := career.data
	_room = Lifestyle.trophy_room(c, career.tuning)
	_shown = on_display(c, int(_room.get("capacity", -1)))
	_list.add_child(_summary(c))
	for sh in Trophies.SHELVES:
		_list.add_child(BrandUi.section("%s Shelf" % sh[1]))
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", Brand.SPACE_2)
		grid.add_theme_constant_override("v_separation", Brand.SPACE_2)
		_list.add_child(grid)
		for d in Trophies.shelf(str(sh[0])):
			_add_slot(grid, c, d)
	if OS.is_debug_build():
		_list.add_child(BrandUi.button("Debug: Grant trophy", _debug_picker, "secondary", "plus"))


## "TROPHIES EARNED: X / 21" with a progress rule, and the total wins.
func _summary(c: CareerData) -> BrandCard:
	var card := BrandUi.card("accent")
	var got := Trophies.unique_count(c)
	var all := Trophies.total()
	# The player's face beside the count.
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", Brand.SPACE_3)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.content.add_child(who)
	var face := KickerAvatar.for_career(c, KickerAvatar.Framing.BADGE, 96.0)
	face.name = "Avatar"
	who.add_child(face)
	var count := BrandUi.text("Trophies Earned: %d / %d" % [got, all], "Heading")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(count)
	var bar := Control.new()
	bar.custom_minimum_size.y = Brand.BAR_H
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Brand.INK_3
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(back)
	var fill := ColorRect.new()
	fill.color = Brand.RED
	fill.anchor_bottom = 1.0
	fill.anchor_right = float(got) / maxf(all, 1)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	card.content.add_child(bar)
	var wins := 0
	for id in Trophies.ids():
		wins += Trophies.count(c, id)
	card.content.add_child(BrandUi.text("%d trophies won in all. Tap a trophy for its story." % wins
		if wins > 0 else "Every trophy starts locked. Tap one to see how to earn it.", "Caption", Brand.GREY))
	var cap := int(_room.get("capacity", -1))
	if cap >= 0:
		var stored := got - _shown.size()
		card.content.add_child(BrandUi.text("%s: room for %d on show%s. A bigger home shows more (Shop); a Mansion shows them all, with counts."
			% [_room.get("name", "Shelf"), cap, (", %d in storage" % stored) if stored > 0 else ""], "Caption", Brand.GREY))
	return card


## Earned trophy ids on show with room for `capacity` (-1 = all): Legacy and
## Pro first, then College and High School, each shelf in order.
static func on_display(c: CareerData, capacity: int) -> Dictionary:
	var out := {}
	for i in range(Trophies.SHELVES.size() - 1, -1, -1):
		for d in Trophies.shelf(str(Trophies.SHELVES[i][0])):
			if Trophies.count(c, str(d["id"])) > 0 and (capacity < 0 or out.size() < capacity):
				out[str(d["id"])] = true
	return out


func _add_slot(grid: GridContainer, c: CareerData, d: Dictionary) -> void:
	var id := str(d["id"])
	var n := Trophies.count(c, id)
	var locked := n == 0
	var stored := not locked and not _shown.has(id)
	var counts := bool(_room.get("counts", true))
	var b := Button.new()
	b.name = "Slot_" + id
	b.flat = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = str(d["name"])
	var card := BrandUi.card("card" if locked else "raised")
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(card)
	var v := card.content
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var art := HBoxContainer.new()
	art.alignment = BoxContainer.ALIGNMENT_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_theme_constant_override("separation", 0)
	v.add_child(art)
	var ring := id == "pro_league_champs"
	art.add_child(TrophyArt.rect(id, SLOT_IMAGE * (0.8 if ring else 1.0), locked))
	if ring:
		art.add_child(_ring(n if counts else 0, locked, SLOT_IMAGE * 0.42))
	if stored:
		art.modulate.a = 0.4
	var name_l := BrandTheme.label(str(d["name"]), "Caption", Brand.GREY if locked else Brand.WHITE)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	if stored:
		var st := BrandTheme.label("In storage", "Caption", Brand.GREY_DIM)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(st)
	if locked:
		var hint := BrandTheme.label(Trophies.short_hint(id), "Caption", Brand.GREY_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hint)
	b.pressed.connect(_open_detail.bind(id))
	grid.add_child(b)
	if Trophies.repeatable(id) and n >= 2 and counts:
		_badge(b, "x%d" % n)
	# A Button doesn't size to its children: follow the card (wrapped names).
	var fit := func() -> void: b.custom_minimum_size.y = card.get_combined_minimum_size().y
	card.minimum_size_changed.connect(fit)
	fit.call()


## The count badge in the slot's top-right corner.
func _badge(host: Control, text: String) -> void:
	var chip := BrandUi.chip(text, "red")
	chip.name = "Badge"
	host.add_child(chip)
	chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, Brand.SPACE_1)
	chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## The championship ring (League Champions): the same count as the trophy.
func _ring(n: int, locked: bool, px: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	v.add_child(TrophyArt.rect(Trophies.RING_ID, px, locked))
	if n >= 1:
		var l := BrandTheme.label("x%d" % n, "Eyebrow", Brand.RED_HOT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return v


# --- detail panel ---------------------------------------------------------------------

func _open_detail(id: String) -> void:
	var c := career.data
	var d := Trophies.def(id)
	var recs := Trophies.records(c, id)
	var locked := recs.is_empty()
	var v := BrandUi.modal(self, str(d.get("name", id)))
	var art := HBoxContainer.new()
	art.alignment = BoxContainer.ALIGNMENT_CENTER
	art.add_theme_constant_override("separation", Brand.SPACE_3)
	v.add_child(art)
	art.add_child(TrophyArt.rect(id, DETAIL_IMAGE, locked))
	if id == "pro_league_champs":
		art.add_child(_ring(recs.size(), locked, DETAIL_IMAGE * 0.45))
	var chips := BrandUi.chip_flow()
	v.add_child(chips)
	var shelf_name := ""
	for sh in Trophies.SHELVES:
		if sh[0] == d.get("shelf", ""):
			shelf_name = str(sh[1])
	chips.add_child(BrandUi.chip(shelf_name, "outline"))
	if locked:
		chips.add_child(BrandUi.chip("Locked", "neutral", "lock"))
	elif Trophies.repeatable(id):
		chips.add_child(BrandUi.chip("Won %d time%s" % [recs.size(), "" if recs.size() == 1 else "s"], "red", "trophy"))
	else:
		chips.add_child(BrandUi.chip("Earned", "red", "check"))
	if not Trophies.repeatable(id):
		chips.add_child(BrandUi.chip("One-time honor", "neutral"))
	v.add_child(BrandUi.text(str(d.get("desc", ""))))
	if locked:
		v.add_child(BrandTheme.label("How to earn", "Eyebrow", Brand.RED_HOT))
		v.add_child(BrandUi.text(Trophies.hint(id), "Body", Brand.GREY))
	else:
		v.add_child(BrandTheme.label("Total times won: %d" % recs.size(), "Eyebrow", Brand.WHITE))
		if id == "pro_league_champs":
			v.add_child(BrandUi.text("Championship rings: %d" % recs.size(), "Caption", Brand.GREY))
		var sc := TouchScroll.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.y = minf(150.0 * recs.size(), 520.0)
		v.add_child(sc)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_theme_constant_override("separation", Brand.SPACE_2)
		sc.add_child(rows)
		for i in range(recs.size() - 1, -1, -1):  # newest first
			rows.add_child(_record_row(recs[i]))
	v.add_child(BrandUi.button("Close", func() -> void: UiKit.modal_root(v).queue_free(), "primary", "check"))


## One win: "2027  ·  Hoboken High School", the label (bowl name ...), the stat line.
func _record_row(r: Dictionary) -> BrandCard:
	var card := BrandUi.card("card")
	var head := "%d  ·  %s" % [int(r.get("season_year", 0)), str(r.get("team_name", ""))]
	card.content.add_child(BrandUi.text(head, "BodyStrong"))
	if str(r.get("label", "")) != "":
		card.content.add_child(BrandUi.text(str(r["label"]), "Caption", Brand.WHITE))
	if str(r.get("stats", "")) != "":
		card.content.add_child(BrandUi.text(str(r["stats"]), "Caption", Brand.GREY))
	return card


# --- debug ----------------------------------------------------------------------------

## Debug builds only: pick any trophy to add to this career (saved).
func _debug_picker() -> void:
	if not OS.is_debug_build():
		return
	var v := BrandUi.modal(self, "Debug: Grant trophy")
	var sc := TouchScroll.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 760.0
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(rows)
	for d in Trophies.DEFS:
		var id := str(d["id"])
		var n := Trophies.count(career.data, id)
		rows.add_child(BrandUi.button("%s  (%d)" % [d["name"], n], _debug_grant.bind(id, v), "secondary"))
	v.add_child(BrandUi.button("Close", func() -> void: UiKit.modal_root(v).queue_free(), "primary", "check"))


func _debug_grant(id: String, modal_content: Control) -> void:
	var e := Trophies.debug_grant(career.data, id)
	if not e.is_empty():
		career.save()
		GameState.report_trophies([e])
	else:
		Toast.show_message("NOT GRANTED", "%s is one-time and already earned." % Trophies.def(id).get("name", id), "info")
	UiKit.modal_root(modal_content).queue_free()
	_fill()
