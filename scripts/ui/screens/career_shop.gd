extends CareerScreen
## Shop (Hub -> Shop): the Glory Cash lifestyle shop (Lifestyle). Separate from
## the real-money store (StoreScreen), which sells Glory Cash packs.
## Tabs: Transportation, Homes, Add-ons, Investments, Training & Support, and
## My Stuff (everything owned, with Sell / Let go, and the season's totals:
## upkeep, staff, income, salary; then last season's Income & Expenses).
## An item card: picture (res://assets/shop/items/<id>.png, or a placeholder:
## the category icon and the name), name, price, upkeep / income / cost per
## season, the pitch and the catch, effect chips. Locked items are greyed out
## with what they need ("Pro · 85+ OVR", "Needs Upper Class Home or better");
## items you can't afford yet say "Need X more GC". Buying and selling ask first.

## The open tab (kept across rebuilds).
static var tab := Lifestyle.VEHICLES

const MY_STUFF := "mine"
const TABS := [[Lifestyle.VEHICLES, "Transportation"], [Lifestyle.HOMES, "Homes"],
	[Lifestyle.ADDONS, "Add-ons"], [Lifestyle.INVESTMENTS, "Investments"],
	[Lifestyle.STAFF, "Training & Support"], [MY_STUFF, "My Stuff"]]
## The picture's height on an item card (a 4:3 picture: about 320 x 240,
## centered), the placeholder's (no picture yet), and My Stuff's thumbnail.
const IMAGE_HEIGHT := 240
const PLACEHOLDER_HEIGHT := 120
const THUMB := 96


func _build(col: VBoxContainer) -> void:
	var c := career.data
	col.add_child(UiKit.title_block("SHOP", "%d Glory Cash to spend" % c.glory_cash))
	col.add_child(_tab_strip())
	var list := UiKit.scroll_list(col)
	list.add_theme_constant_override("separation", 12)
	if tab == MY_STUFF:
		_my_stuff(list)
	else:
		_category(list, tab)
	UiKit.stagger(list, 0.03)
	col.add_child(UiKit.button("Back", go_back, UiKit.SECONDARY, "back"))


## The tabs: one row of buttons at their natural width, scrolled sideways
## (a portrait phone shows about three), the open tab scrolled into view.
func _tab_strip() -> Control:
	var sc := TouchScroll.new()
	sc.name = "Tabs"
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = UiTokens.BUTTON_HEIGHT + 4
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	sc.add_child(row)
	var open: Button = null
	for tb in TABS:
		var b := UiKit.button(str(tb[1]), _show.bind(str(tb[0])), UiKit.PRIMARY if tab == tb[0] else UiKit.SECONDARY)
		b.name = "Tab_" + str(tb[0])
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		# Sized to its whole label (the strip scrolls instead): ~19 px a letter
		# in the condensed button face, plus the button's padding.
		b.custom_minimum_size.x = maxf(150.0, 19.0 * str(tb[1]).length() + 64.0)
		row.add_child(b)
		if tab == tb[0]:
			open = b
	if open != null:
		var show_open := func() -> void:
			if is_instance_valid(sc) and is_instance_valid(open):
				sc.ensure_control_visible(open)
		show_open.call_deferred()
	return sc


func _show(which: String) -> void:
	if which != tab:
		tab = which
		Screens.go(Screens.CAREER_SHOP)


# --- a category -------------------------------------------------------------------------

func _category(list: VBoxContainer, cat: String) -> void:
	var c := career.data
	var t := career.tuning
	match cat:
		Lifestyle.HOMES:
			list.add_child(UiKit.label("Only your primary home's perks count (the best home you own). "
				+ "A Lake House is a second home: its perks add on top.", 22, UiKit.MUTED))
		Lifestyle.ADDONS:
			list.add_child(UiKit.label("Add-ons go in a free slot of an Upper Class Home, Lake House or Mansion "
				+ "(3 slots each).", 22, UiKit.MUTED))
		Lifestyle.VEHICLES:
			list.add_child(UiKit.label("Only your best car counts for the commute. Upgrading a used ride "
				+ "trades it in for %d%% of its price." % roundi(t.ls_trade_in * 100.0), 22, UiKit.MUTED))
		Lifestyle.STAFF:
			list.add_child(UiKit.label("Staff cost Glory Cash every season (paid when hired, then at each season "
				+ "end). Let them go any time, for free.", 22, UiKit.MUTED))
	var groups := {"owned": [], "open": [], "locked": []}
	for d in Lifestyle.in_category(cat):
		var id := str(d["id"])
		var key := "owned" if Lifestyle.owns(c, id) else ("locked" if Lifestyle.locked(c, id, t) else "open")
		groups[key].append(d)
	for key in ["open", "owned", "locked"]:
		if groups[key].is_empty():
			continue
		list.add_child(UiKit.section({"open": "AVAILABLE", "owned": "YOURS", "locked": "LOCKED"}[key]))
		for d in groups[key]:
			list.add_child(_card(d, key))


func _card(d: Dictionary, state: String) -> PanelContainer:
	var c := career.data
	var t := career.tuning
	var id := str(d["id"])
	var locked := state == "locked"
	var col: Color = UiKit.GOOD if state == "owned" else (UiKit.ACCENT if not locked else Color(1, 1, 1, 0.15))
	var parts := UiKit.card(col, 6)
	var panel: PanelContainer = parts[0]
	panel.name = "Item_" + id
	var v: VBoxContainer = parts[1]
	v.add_child(picture(d, Vector2(0, IMAGE_HEIGHT if has_picture(d) else PLACEHOLDER_HEIGHT), locked))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := UiKit.label(str(d.get("name", id)), 30, UiKit.TEXT if not locked else UiKit.MUTED, UiTokens.FONT_DISPLAY)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	var price := UiKit.label(price_text(c, d, t), 26, UiKit.ACCENT if not locked else UiKit.MUTED, UiTokens.FONT_CONDENSED)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(price)
	v.add_child(head)
	var per := per_season_text(d)
	if per != "":
		v.add_child(UiKit.label(per, 22, UiKit.MUTED))
	v.add_child(UiKit.label(str(d.get("pitch", "")), 22, UiKit.TEXT if not locked else UiKit.MUTED))
	v.add_child(UiKit.label("Catch: " + str(d.get("catch", "")), 22, UiKit.WARN if not locked else UiKit.MUTED))
	v.add_child(_chips(d, locked))
	if state == "owned":
		v.add_child(UiKit.chip("OWNED" if str(d.get("category", "")) != Lifestyle.STAFF else "ON STAFF",
			UiKit.GOOD, true, "check", 22))
	elif locked:
		var why := Lifestyle.lock_reason(c, id, t)
		v.add_child(UiKit.chip(why, UiKit.MUTED, false, "lock", 22))
	else:
		var chk := Lifestyle.can_buy(c, id, t)
		var hire := str(d.get("category", "")) == Lifestyle.STAFF
		var b := UiKit.button(("Hire  (%d GC)" if hire else "Buy  (%d GC)") % int(chk["price"]) if chk["ok"]
			else str(chk["reason"]), _ask_buy.bind(id), UiKit.PRIMARY if chk["ok"] else UiKit.SECONDARY,
			"plus" if chk["ok"] else "lock")
		b.name = "Buy"
		b.disabled = not chk["ok"]
		v.add_child(b)
	if locked:
		panel.modulate.a = 0.6
	return panel


static func has_picture(d: Dictionary) -> bool:
	var path := str(d.get("image", ""))
	return path != "" and ResourceLoader.exists(path)


## The item's picture (size: 0 width = the card's full width), or a clean
## placeholder: the category icon and the name (just the icon when
## with_name is false, beside a name already shown).
static func picture(d: Dictionary, size: Vector2, dim := false, with_name := true) -> Control:
	if has_picture(d):
		var r := TextureRect.new()
		r.name = "Picture"
		r.texture = load(str(d["image"]))
		r.custom_minimum_size = size
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if dim:
			r.modulate = Color(0.4, 0.4, 0.4)
		return r
	var parts := UiKit.card(Color(0, 0, 0, 0), 6)
	var box: PanelContainer = parts[0]
	box.name = "Placeholder"
	box.custom_minimum_size = size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v: VBoxContainer = parts[1]
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := UiIcons.rect(Lifestyle.category_icon(str(d.get("category", ""))), UiKit.MUTED if dim else UiKit.ACCENT,
		56 if with_name else 40)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	if with_name:
		var l := UiKit.label(str(d.get("name", "")).to_upper(), 22, UiKit.MUTED, UiTokens.FONT_CONDENSED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return box


## "120 GC" (staff: "20 GC / season"; a trade-in: "60 GC (36 with trade-in)").
static func price_text(c: CareerData, d: Dictionary, t: CareerTuning) -> String:
	var id := str(d["id"])
	if str(d.get("category", "")) == Lifestyle.STAFF:
		return "%d GC / season" % int(d.get("cost_per_season", 0))
	var price := int(d.get("price", 0))
	var ti := Lifestyle.trade_in_value(c, id, t)
	if ti > 0 and not Lifestyle.owns(c, id):
		return "%d GC  (%d with trade-in)" % [price, price - ti]
	return "%d GC" % price


## "Upkeep 6 GC / season", "Income 42 GC / season", "Income 100 to 360 GC".
static func per_season_text(d: Dictionary) -> String:
	var rr: Variant = d.get("income_range", [])
	if rr is Array and rr.size() == 2:
		return "Income %d to %d GC / season" % [int(rr[0]), int(rr[1])]
	if int(d.get("income_per_season", 0)) > 0:
		return "Income %d GC / season" % int(d["income_per_season"])
	if int(d.get("upkeep_per_season", 0)) > 0:
		return "Upkeep %d GC / season" % int(d["upkeep_per_season"])
	if str(d.get("category", "")) == Lifestyle.INVESTMENTS:
		return "No income"
	if str(d.get("category", "")) != Lifestyle.STAFF:
		return "No upkeep"
	return ""


func _chips(d: Dictionary, locked: bool) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in Lifestyle.effect_chips(d):
		var good: bool = ch["good"]
		flow.add_child(UiKit.chip(str(ch["text"]), UiKit.MUTED if locked else (UiKit.GOOD if good else UiKit.BAD),
			false, "", 20))
	return flow


func _ask_buy(id: String) -> void:
	var c := career.data
	var t := career.tuning
	var d := Lifestyle.item(id)
	var chk := Lifestyle.can_buy(c, id, t)
	if not chk["ok"]:
		return
	var hire := str(d.get("category", "")) == Lifestyle.STAFF
	var msg := "%s\nCatch: %s\n" % [d.get("pitch", ""), d.get("catch", "")]
	var ti := Lifestyle.trade_in_value(c, id, t)
	if ti > 0:
		msg += "Trades in your %s for %d GC.\n" % [Lifestyle.item(str(d.get("trade_in", ""))).get("name", ""), ti]
	var per := per_season_text(d)
	if per != "" and not per.begins_with("No "):
		msg += per + ".\n"
	if hire:
		msg += "Costs %d Glory Cash now (this season) and again at every season end." % int(chk["price"])
	else:
		msg += "Costs %d Glory Cash. You'll have %d left." % [int(chk["price"]), c.glory_cash - int(chk["price"])]
	UiKit.confirm(self, ("HIRE %s?" if hire else "BUY %s?") % str(d.get("name", id)).to_upper(), msg,
		"Hire" if hire else "Buy", func() -> void:
			if Lifestyle.buy(career.data, id, career.tuning):
				career.save()
				Toast.show_message("YOURS", "%s %s." % [d.get("name", id), "joins your staff" if hire else "is yours"], "info")
			Screens.go(Screens.CAREER_SHOP))


# --- my stuff -----------------------------------------------------------------------------

func _my_stuff(list: VBoxContainer) -> void:
	var c := career.data
	var t := career.tuning
	var tot := Lifestyle.season_totals(c, t)
	list.add_child(UiKit.section("EVERY SEASON"))
	if tot["salary"] > 0:
		list.add_child(UiKit.stat_row("Pro salary", "+%d GC" % tot["salary"], UiKit.GOOD, "money"))
	list.add_child(UiKit.stat_row("Investment income", "+%d GC" % tot["income"], UiKit.GOOD if tot["income"] > 0 else UiKit.MUTED))
	list.add_child(UiKit.stat_row("Upkeep", "-%d GC" % tot["upkeep"], UiKit.BAD if tot["upkeep"] > 0 else UiKit.MUTED))
	list.add_child(UiKit.stat_row("Staff", "-%d GC" % tot["staff"], UiKit.BAD if tot["staff"] > 0 else UiKit.MUTED))
	var net: int = tot["salary"] + tot["income"] - tot["upkeep"] - tot["staff"]
	list.add_child(UiKit.stat_row("Net per season", "%+d GC" % net, UiKit.GOOD if net >= 0 else UiKit.BAD, "skill"))
	list.add_child(UiKit.label("Paid at the end of each season (investment income can vary). If you can't cover "
		+ "the bills, staff go first, then your most expensive car or home is repossessed.", 22, UiKit.MUTED))
	var owned := Lifestyle.owned_items(c)
	list.add_child(UiKit.section("YOUR STUFF (%d)" % owned.size()))
	if owned.is_empty():
		list.add_child(UiKit.label("Nothing yet. Your first ride is in Transportation.", 24, UiKit.MUTED))
	var primary := Lifestyle.primary_home(c)
	for d in owned:
		list.add_child(_owned_row(d, primary))
	var rep: Dictionary = Lifestyle.state(c)["report"]
	var lines: Array = rep.get("lines", []) if rep.get("lines") is Array else []
	if not lines.is_empty():
		list.add_child(UiKit.section("LAST SEASON: INCOME & EXPENSES"))
		for r in lines:
			list.add_child(CareerUi.ledger_row(r))


func _owned_row(d: Dictionary, primary: String) -> PanelContainer:
	var c := career.data
	var t := career.tuning
	var id := str(d["id"])
	var parts := UiKit.card(UiKit.GOOD, 6)
	var panel: PanelContainer = parts[0]
	panel.name = "Owned_" + id
	var v: VBoxContainer = parts[1]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(picture(d, Vector2(THUMB, THUMB), false, false))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(UiKit.label(str(d.get("name", id)), 28, UiKit.TEXT, UiTokens.FONT_DISPLAY))
	var note := Lifestyle.category_name(str(d.get("category", "")))
	if id == primary:
		note += " · primary home"
	elif bool(d.get("second_home", false)):
		note += " · second home"
	elif str(d.get("category", "")) == Lifestyle.HOMES:
		note += " · not your primary home (perks don't count)"
	var home := str((Lifestyle.state(c)["addons"] as Dictionary).get(id, ""))
	if home != "":
		note += " · in your %s" % Lifestyle.item(home).get("name", home)
	if int(d.get("slots", 0)) > 0:
		note += " · %d/%d add-on slots used" % [Lifestyle.slots_used(c, id), int(d["slots"])]
	if Lifestyle.failing(c, id):
		note += " · failing"
	info.add_child(UiKit.label(note, 20, UiKit.MUTED))
	var per := per_season_text(d) if str(d.get("category", "")) != Lifestyle.STAFF else price_text(c, d, t)
	if per != "":
		info.add_child(UiKit.label(per, 20, UiKit.MUTED))
	head.add_child(info)
	v.add_child(head)
	var staff := str(d.get("category", "")) == Lifestyle.STAFF
	var cs := Lifestyle.can_sell(c, id)
	var b := UiKit.button("Let go" if staff else ("Sell  (+%d GC)" % Lifestyle.sell_value(c, id, t) if cs["ok"]
		else str(cs["reason"])), _ask_sell.bind(id), UiKit.SECONDARY, "trash")
	b.name = "Sell"
	b.disabled = not cs["ok"]
	v.add_child(b)
	return panel


func _ask_sell(id: String) -> void:
	var c := career.data
	var t := career.tuning
	var d := Lifestyle.item(id)
	var staff := str(d.get("category", "")) == Lifestyle.STAFF
	var msg := ""
	if staff:
		msg = "No refund for this season, and no more costs from next season."
	else:
		msg = "You get %d Glory Cash back (%d%% of what you paid)." % [Lifestyle.sell_value(c, id, t),
			roundi(Lifestyle.sell_rate(c, id, t) * 100.0)]
		var stranded := Lifestyle.stranded_addons(c, id) if str(d.get("category", "")) == Lifestyle.HOMES else []
		if not stranded.is_empty():
			var names := PackedStringArray()
			var extra := 0
			for a in stranded:
				names.append(str(Lifestyle.item(a).get("name", a)))
				extra += Lifestyle.sell_value(c, a, t)
			msg += "\nNo room for your %s anywhere else: sold with it (+%d GC)." % [", ".join(names), extra]
	UiKit.confirm(self, ("LET GO %s?" if staff else "SELL %s?") % str(d.get("name", id)).to_upper(), msg,
		"Let go" if staff else "Sell", func() -> void:
			if Lifestyle.sell(career.data, id, career.tuning) >= 0:
				career.save()
			Screens.go(Screens.CAREER_SHOP))
