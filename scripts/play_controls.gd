extends RefCounted
## One source of truth for the visible action prompt, click and hotkey.
## Storage, task replacement and all costs stay with Campaign / ExpeditionState.

static func nearby(g: Node2D) -> Workstation:
	var actor: Survivor = g.survivors[g.selected_id]
	var best: Workstation
	var distance := 86.0
	for station: Workstation in [g.exit_door,g.water_store,g.facility,g.bed,g.dining_table,g.stove]:
		var separation := station.position.distance_to(actor.position)
		if separation < distance:
			best = station
			distance = separation
	return best

static func priority(g: Node2D) -> String:
	var a: Survivor = g.survivors[g.selected_id]
	if a.infection > 0 or a.injury >= 25 or a.illness >= 25: return "heal"
	if a.person.thirst > 55 and a.person.thirst >= a.hunger: return "water"
	if a.hunger >= 55 and g.inventory.amount("meals") > 0: return "eat"
	if a.fatigue >= 60: return "sleep"
	if g.inventory.amount("meals") < g.survivors.filter(func(person): return person.health > 0).size(): return "cook"
	if g.upkeep.integrity < 82: return "repair"
	return "mission"

static func suggest(g: Node2D) -> String:
	var id := priority(g)
	if id == "mission": return "查看委托"
	if id == "water": return "饮水" if g.inventory.amount("water") > 0 else "净水"
	if id == "cook" and not g.inventory.can_take(TaskCatalog.TASKS[id]["cost"]): return "打开厨房"
	if id == "heal" and g.inventory.amount("medicine") == 0: return "查看伤情"
	return TaskCatalog.label_for(id)

static func quick_order(g: Node2D) -> void:
	if g.cycle.phase != "day" or CampaignPanels.blocked(g) or CampaignPanels.current(g) != null or not g.placement.is_empty(): return
	var actor: Survivor = g.survivors[g.selected_id]
	if actor.health <= 0: return
	# A recommendation is never permission to overwrite work in progress.
	if not actor.orders.is_empty() or g._external_busy(g.selected_id) or not actor.route.is_empty(): return
	var id := priority(g)
	match id:
		"mission": g.briefing.toggle()
		"water":
			if g.inventory.amount("water") > 0: g.begin_drink()
			else: g.interface.open_workshop("kitchen")
		"cook":
			if g.inventory.can_take(TaskCatalog.TASKS[id]["cost"]): g.open_station_fast(id)
			else: g.interface.open_workshop("kitchen")
		"heal":
			if g.inventory.amount("medicine") > 0: g.open_station_fast(id)
			else: g.open_center(5)
		_: g.open_station_fast(id)

static func key(g: Node2D, event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.physical_keycode not in [KEY_E,KEY_Q,KEY_ENTER,KEY_KP_ENTER]: return false
	if CampaignPanels.blocked(g) or CampaignPanels.current(g) != null: return false
	if g.cycle.phase == "day" and not g.context_open and g.placement.is_empty():
		if event.physical_keycode == KEY_E:
			var station := nearby(g)
			if station != null: station.clicked.emit()
			else: g.compact.notice("靠近设施按 E，或直接点击设施安排工作。")
			return true
		if event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:
			var a: Survivor = g.survivors[g.selected_id]
			if a.orders.is_empty() and not g._external_busy(g.selected_id) and a.route.is_empty(): quick_order(g)
			return true
	if g.cycle.phase == "scavenge" and event.physical_keycode == KEY_Q and not g.paused:
		evade(g)
		return true
	return false

static func evade(g: Node2D) -> void:
	if g.cycle.phase != "scavenge" or g.paused or CampaignPanels.blocked(g): return
	var f: ExpeditionState = g.expedition
	if not f.backstep(g.survivors[f.actor_id]):
		g.compact.notice("无法后撤 · 检查退路、负重、精神和动作时间")
		return
	g.interface.has_move_target = false
	g.interface.target_enemy = -1
	g.cycle.return_requested = false
	g.expedition_view.search_held = false
	g.neighborhood.cancel()
	g.districts.work.clear()
	g.game_audio.combat_cue("dodge")

static func hint(g: Node2D) -> String:
	if g.paused: return "已暂停     空格继续"
	if g.cycle.phase == "day":
		var station := nearby(g)
		if station != null: return "E  " + station.display_name + "     双击奔跑     Shift 追加任务"
		return "点击设施安排工作     1–5 选人     空格暂停"
	var f: ExpeditionState = g.expedition
	if g.cycle.phase == "returning": return "天亮了，正在沿路撤回"
	if g.cycle.return_requested: return "正在返回入口     移动或按 T 取消"
	if Input.is_physical_key_pressed(KEY_ALT):return "观察中    白线为攻击距离，留意门和家具遮挡"
	if f.stepping(): return "后撤中"
	if f.climb_target >= 0: return "攀爬中"
	if f.interior.nearby(f) >= 0: return "Alt 观察     E 开关门     X 开窗或翻越"
	if not g.neighborhood.nearby(g).is_empty(): return "E  " + NeighborhoodSystem.NODES[g.neighborhood.nearby(g)]["name"]
	if f.nearby_site() >= 0: return "按住 E 搜索     Ctrl 安静     Shift 快速 · 高噪声"
	if f.route_in_range(): return "按住 E 清理通路"
	if absf(f.player_x-f.nearest_ladder(f.player_x)) < 48: return "W / S  上下楼"
	if f.exit_side() != 0: return "D 向右探索     Ctrl 潜行     E 离开"
	return "Ctrl 潜行     Shift 奔跑     Alt 观察     J 攻击     Q 后撤"
