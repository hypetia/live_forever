class_name CompactHud
extends CanvasLayer
## Quiet play HUD: four positive gauges, resource pictograms and contextual actions.
const PlayControls = preload("res://scripts/play_controls.gd")
var place: Label
var prompt: Label
var quick: Button
var call_button: Button
var evade_button: Button
var mission: Label
var sound_meter: Control
var game: Node2D
var root: Control
var menu_button: Button
var end_button: Button
var save_button: Button
var goal_button: Button
var camp_button:Button
var home_button: Button
var temperature: Label
var toast: Label
var old_buttons: Array[Button] = []
var old_labels: Array[Label] = []
var resource_buttons: Dictionary = {}
var last_toast := ""
var toast_remaining := 0.0

func _ready() -> void:
	layer = 6
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	place = game.interface.label(root,"",Vector2(209,15),Vector2(160,33),19,GameUi.ACCENT)
	prompt = game.interface.label(root,"",Vector2(32,747),Vector2(672,31),17,GameUi.SECONDARY)
	mission = game.interface.label(root,"",Vector2(195,82),Vector2(865,34),17,GameUi.TEXT)
	mission.add_theme_color_override("font_shadow_color",Color.BLACK)
	mission.add_theme_constant_override("shadow_offset_y",2)
	quick = game.interface.button(root,"",Vector2(1126,791),Vector2(276,42),_quick_pressed)
	evade_button = game.interface.button(root,"后撤 Q",Vector2(801,816),Vector2(118,62),func(): PlayControls.evade(game))
	call_button = game.interface.button(root,"",Vector2(1150,85),Vector2(252,41),func():game.director.relay.call_allies(game))
	call_button.tooltip_text = "消耗1次接应，在面前放出持续18秒的声源。"
	evade_button.tooltip_text = "向身后退一步，消耗4精神。无法穿过门，仍会受伤。"
	sound_meter = Control.new()
	sound_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound_meter.position = Vector2(650,812)
	sound_meter.size = Vector2(138,62)
	root.add_child(sound_meter)
	sound_meter.draw.connect(_meter)
	var backdrop := Node2D.new()
	backdrop.z_index = -5
	var frame := CanvasLayer.new()
	frame.layer = 1
	game.add_child(frame)
	frame.add_child(backdrop)
	backdrop.draw.connect(func():
		backdrop.draw_rect(Rect2(0,0,1440,65),Color("0a1215ec"))
		backdrop.draw_rect(Rect2(0,742,1440,158),Color("0b1215f0"))
		backdrop.draw_line(Vector2(32,739),Vector2(1408,739),Color("9a8967"),1)
		backdrop.draw_line(Vector2(32,64),Vector2(1408,64),Color("465351"),1)
		for band in range(20):
			backdrop.draw_rect(Rect2(0,band*5,1440,5),Color(0.035,0.05,0.055,maxf(0,0.92-band*0.046)))
			backdrop.draw_rect(Rect2(0,900-band*7,1440,7),Color(0.03,0.045,0.05,maxf(0,0.9-band*0.045)))
	)
	for child in game.hud.get_children():
		if child is Label and child != game.clock_label and child != game.game_over_label and not game.context_nodes.has(child): old_labels.append(child)
		if child is Button:
			if game.context_nodes.has(child): continue
			if child == game.pause_button or child == game.speed_button: continue
			if "菜单" in child.text: menu_button = child
			elif "结束白天" in child.text: end_button = child
			else: old_buttons.append(child)
	for node in [game.clock_label,game.day_bar,game.pause_button,game.speed_button,menu_button,end_button]:
		if is_instance_valid(node): node.reparent(root)
	save_button = game.interface.button(root,"存",Vector2(1306,16),Vector2(36,32),func(): game.save_game())
	save_button.tooltip_text = "保存 F6 · 读取 F9"
	goal_button = game.interface.button(root,"撤离",Vector2(1120,798),Vector2(82,36),func(): game.interface.open_workshop("campaign"))
	home_button = game.interface.button(root,"家",Vector2(365,16),Vector2(70,32),func(): game.residence_view.toggle())
	temperature = game.interface.label(root,"",Vector2(457,18),Vector2(108,28),17)
	temperature.mouse_filter = Control.MOUSE_FILTER_PASS
	toast = game.interface.label(root,"",Vector2(35,747),Vector2(780,30),15,Color("d2c6a5"))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.clip_text = true
	for key in ShelterInventory.NAMES:
		var index := resource_buttons.size()
		var button: Button = game.interface.button(root,"",Vector2(574+index*86,14),Vector2(80,38),func(): game.open_center(1))
		button.tooltip_text = ShelterInventory.NAMES[key]
		button.add_theme_font_size_override("font_size",15)
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover",game._style(Color(0.2,0.25,0.22,0.4),Color(0,0,0,0)))
		resource_buttons[key] = button
		button.draw.connect(_resource_icon.bind(button,key))
	var atmosphere := CanvasLayer.new()
	atmosphere.layer = 2
	game.add_child(atmosphere)
	var film := ColorRect.new()
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment(){
 vec2 p=SCREEN_UV-vec2(0.5);
 float edge=smoothstep(0.08,0.38,dot(p,p*vec2(1.0,0.85)));
 COLOR=vec4(0.005,0.01,0.015,edge*0.35);
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	film.material = material
	atmosphere.add_child(film)
	for button in [game.pause_button,game.speed_button,menu_button,save_button]:
		for state in ["normal","hover","pressed","disabled","focus"]:
			var box: StyleBoxFlat = game._style(Color(0.04,0.06,0.065,0.72),Color(0.35,0.39,0.35,0.35),3)
			box.content_margin_left = 4
			box.content_margin_right = 4
			box.content_margin_top = 3
			box.content_margin_bottom = 3
			button.add_theme_stylebox_override(state,box)
	GameUi.primary(end_button)
	GameUi.primary(quick)
	quick.focus_mode = Control.FOCUS_NONE
	home_button.text = "家园"
	camp_button=game.interface.button(root,"营地 F5",Vector2(946,746),Vector2(110,36),func():game.camp_view.show_page("situation"))
	refresh()

func _process(delta: float) -> void:
	toast_remaining = maxf(0,toast_remaining-delta)
	toast.visible = toast_remaining > 0 and game.cycle.phase in ["day","scavenge","returning"] and game.placement.is_empty()
	prompt.visible = not toast.visible and game.cycle.phase in ["day","scavenge","returning"] and game.placement.is_empty()
	queue_redraw_canvas()

func queue_redraw_canvas() -> void:
	for card in game.cards:
		if card is SurvivorCard and card.visible: card.queue_redraw()

func refresh() -> void:
	if not is_instance_valid(root):return
	var day: bool = game.cycle.phase == "day"
	var field: bool = game.expedition.active
	camp_button.visible=day and game.camp.enabled
	home_button.visible = day
	home_button.tooltip_text = game.residence.title() + " · 家园 H\n安防耐久%d / 噪声%d" % [roundi(game.residence.condition),roundi(game.residence.noise)]
	for node in [game.main_title,game.subtitle,game.upkeep_label,game.phase_label,game.stock_label,game.save_label,game.tutorial_label,game.log_label]: node.hide()
	for label in old_labels:
		if is_instance_valid(label): label.hide()
	for button in old_buttons:
		if is_instance_valid(button):button.hide()
	game.interface.climate_label.hide()
	game.clock_label.position = Vector2(34,15)
	game.clock_label.size = Vector2(168,32)
	game.clock_label.add_theme_font_size_override("font_size",23)
	var minute := int(CampaignCycle.minute(game.simulation_time))
	var current_day: int = game.cycle.night_day if field or game.siege.active else ExpeditionState.day_at(game.simulation_time)
	game.clock_label.text = "%02d   /   %02d:%02d" % [current_day,minute/60,minute%60]
	game.clock_label.tooltip_text = "第%d天 · %s\n20:00日落，06:00天亮\n%s" % [current_day,"已暂停" if game.paused else "时间进行中",game.phase_label.text]
	game.clock_label.mouse_filter = Control.MOUSE_FILTER_PASS
	game.day_bar.position = Vector2(35,53)
	game.day_bar.size = Vector2(155,3)
	game.day_bar.tooltip_text = game.phase_label.text
	game.pause_button.position = Vector2(1216,16)
	game.pause_button.size = Vector2(36,32)
	game.pause_button.text = ">" if game.paused else "II"
	game.pause_button.tooltip_text = "继续 / 暂停 · 空格"
	game.speed_button.position = Vector2(1260,16)
	game.speed_button.size = Vector2(40,32)
	game.speed_button.text = "×%d" % int(game.speed)
	menu_button.position = Vector2(1350,16)
	menu_button.size = Vector2(58,32)
	menu_button.text = "菜单"
	menu_button.tooltip_text = "菜单 Esc · 人物 P · 地图 M"
	menu_button.disabled = game.siege.active
	game.pause_button.size = Vector2(36,32)
	game.speed_button.size = Vector2(40,32)
	menu_button.size = Vector2(58,32)
	save_button.size = Vector2(36,32)
	var inside: float = game.expansion.outside(game)+game.residence.indoor_bonus()+(18 if game.expansion.heater_remaining>0 else 0)
	temperature.text = "%d℃" % (game.expansion.outside(game) if field else inside)
	temperature.tooltip_text = "室外%d℃ / 室内%d℃\n%s" % [game.expansion.outside(game),inside,"炉火剩余%d分钟" % int(game.expansion.heater_remaining*2) if game.expansion.heater_remaining>0 else "炉火熄灭"]
	temperature.add_theme_color_override("font_color",Color("a1bcc2") if inside<6 else Color("d0c5a9"))
	for key in resource_buttons:
		var button: Button = resource_buttons[key]
		button.text = "    %d" % (game.expedition.bag[key] if field else game.inventory.amount(key))
		button.tooltip_text = ("随身" if field else "据点") + ShelterInventory.NAMES[key]
		button.queue_redraw()
	var live_ids: Array = range(game.survivors.size()).filter(func(i): return game.survivors[i].health > 0)
	var count: int = maxi(1, live_ids.size())
	var width: float = minf(254,(1075.0-(count-1)*10)/count)
	for index in range(game.cards.size()):
		var card: Button = game.cards[index]
		if card.get_parent()!=root:card.reparent(root)
		card.position = Vector2(32+live_ids.find(index)*(width+10),790)
		card.size = Vector2(width,94)
		card.text = ""
		card.visible = (day and live_ids.has(index)) or (field and index == game.expedition.actor_id) or (game.siege.active and game.siege.participants.has(index))
		if game.siege.active:
			var defending: int = maxi(1,game.siege.participants.size())
			var defense_width: float = minf(216,(690.0-(defending-1)*8)/defending)
			card.position = Vector2(32+game.siege.participants.find(index)*(defense_width+8),790)
			card.size = Vector2(defense_width,94)
		if field:
			card.position = Vector2(32,790)
			card.size = Vector2(280,94)
		card.tooltip_text = game.survivors[index].display_name+"\n"+Vitals.summary(game.survivors[index])+"\n保暖+%d℃" % game.survivors[index].warmth()+"\n双击查看人物详情 P"
		card.tooltip_text += "\n"+game.self_care.summary(game.survivors[index])
		if game.camp.enabled and game.camp.food.conditions.has(game.survivors[index].person.persona):
			var c:Dictionary=game.camp.food.conditions[game.survivors[index].person.persona]
			card.tooltip_text+='\n营养%d · 发热%d · 肠胃%d · 营地 F5'%[roundi(c['nutrition']),roundi(c['fever']),roundi(c['gut'])]
		card.queue_redraw()
	game.interface.equipment_button.position = Vector2(825,746)
	game.interface.equipment_button.size = Vector2(110,36)
	game.interface.briefing_button.position = Vector2(1067,746)
	game.interface.briefing_button.size = Vector2(125,36)
	game.interface.build_button.position = Vector2(1203,746)
	game.interface.build_button.size = Vector2(90,36)
	game.interface.build_button.text = "建造 B"
	game.interface.build_button.tooltip_text = "床铺、取暖、集水与生活设施 B"
	game.interface.workshop_button.position = Vector2(1304,746)
	game.interface.workshop_button.size = Vector2(98,36)
	game.interface.workshop_button.text = "制作 K"
	game.interface.workshop_button.tooltip_text = "工作台、厨房、净水、种植与生产计划 K"
	end_button.position = Vector2(1224,843)
	end_button.size = Vector2(184,38)
	end_button.text = "结束白天   V"
	goal_button.position = Vector2(1126,843)
	place.visible = day or field or game.siege.active
	place.text = game.expedition.area()["name"] if field else "守夜" if game.siege.active else ChronicleCatalog.SCENARIOS[game.chronicle.scenario]["name"] if game.residence.current == "shelter" else game.residence.title()
	mission.visible = day or field
	if day or field:
		prompt.text = PlayControls.hint(game)
		mission.text = _objective(field)
		mission.position.y = 85 if field else 78
	quick.visible = day and game.placement.is_empty()
	if quick.visible:
		var actor: Survivor = game.survivors[game.selected_id]
		var busy: bool = not actor.orders.is_empty() or game._external_busy(game.selected_id) or not actor.route.is_empty()
		quick.text = "取消行动    Q" if busy else PlayControls.suggest(game)+"    Enter"
		quick.tooltip_text = "取消当前任务与排队行动" if busy else "结合人物需要和库存安排工作"
	call_button.visible = field and game.director.relay.calls>0
	if call_button.visible:
		call_button.disabled = not game.director.relay.can_call(game)
		call_button.text = "接应 C    /    还可用%d次" % game.director.relay.calls
	evade_button.visible = field
	sound_meter.visible = field
	if field:
		var f: ExpeditionState = game.expedition
		evade_button.text = "%.1f s" % f.step_recovery if f.step_recovery > 0 else "后撤 Q"
		evade_button.disabled = game.paused or f.step_recovery > 0 or f.carrying_person or game.cycle.phase != "scavenge"
		sound_meter.queue_redraw()
	end_button.visible = day
	goal_button.visible = day
	goal_button.tooltip_text = game.expansion.objective(game)
	game.interface.placement_hint.position = Vector2(32,747)
	game.interface.placement_hint.size = Vector2(650,32)
	if not game.placement.is_empty():game.interface.placement_hint.text = CampaignCycle.RECIPES[game.placement]["name"]+" · 点击放置"
	var latest: String = game.logs[0] if not game.logs.is_empty() else ""
	if latest != last_toast:
		last_toast = latest
		# Work orders and tutorials do not become a permanent subtitle track.
		if "死亡" in latest or "丢失" in latest or "建成" in latest or "无法" in latest or "不足" in latest or "存档" in latest or "保存" in latest or "失败" in latest:
			toast.text = latest.substr(latest.find("   ")+3).left(44)
			toast_remaining = 3.5
	queue_redraw_canvas()

func _resource_icon(button: Button, key: String) -> void:
	HudIcons.draw(button,key,Vector2(14,19),17,Color("a7ac97"))

func _quick_pressed() -> void:
	if not quick.visible or CampaignPanels.blocked(game) or CampaignPanels.current(game)!=null: return
	var actor: Survivor = game.survivors[game.selected_id]
	var busy: bool = not actor.orders.is_empty() or game._external_busy(game.selected_id) or not actor.route.is_empty()
	# Never turn a stale recommendation into a cancellation just as work starts.
	if busy and quick.text.begins_with("取消"): game.cancel_selected()
	elif not busy and not quick.text.begins_with("取消"): PlayControls.quick_order(game)


func notice(message: String) -> void:
	toast.text = message
	toast_remaining = 2.3


func _objective(field: bool) -> String:
	var d: CampaignDirector = game.director
	if d.status == "ready": return "委托完成    回到营地按 U 领取报酬" if field else "委托完成    U 领取报酬"
	if d.status == "active":
		var info: Dictionary = CampaignDirector.CONTRACTS[d.contract]
		var done := mini(int(info["goal"]),d.progress+d.trip_progress)
		var where := ""
		if info.has("site"):
			var site: Dictionary = LocationCatalog.area(info["map"])["sites"][info["site"]]
			where = "   %d楼  %s" % [int(site["floor"])+1,site["name"]]
		return "%s%s    %d / %d    ·    %s" % [info["name"],where,done,info["goal"],"需生还" if field else "第%d夜前完成"%d.deadline]
	if field:
		var f: ExpeditionState = game.expedition
		var seconds := ceili(6-f.siren_phase()) if f.siren_active() else ceili(36-f.siren_phase())
		var mask := "警报掩护中  %ds    听觉范围 −70%%" % seconds if f.siren_active() else "警报掩护  %ds 后" % seconds
		return "%s     /     06:00 前撤离    T 返程" % mask
	if game.inventory.amount("meals") < game.survivors.filter(func(a):return a.health>0).size():
		return "熟食还不够每人一份    ·    点击灶台备餐"
	return "20:00 安排守夜和外出    ·    U 查看委托"


func _meter() -> void:
	var f: ExpeditionState = game.expedition
	if not f.active: return
	var level := f.audible_noise()
	var tint := Color("9ad8c7") if level < 15 else Color("efbc6a") if level < 50 else Color("ff8060")
	sound_meter.draw_string(GameUi.FONT,Vector2(7,22),"噪声  %02d"%roundi(level),HORIZONTAL_ALIGNMENT_LEFT,128,17,tint)
	for bar in range(12):
		var h := 5+bar
		sound_meter.draw_rect(Rect2(8+bar*9,52-h,6,h),tint if level*12 > bar*100 else Color("344042"))
