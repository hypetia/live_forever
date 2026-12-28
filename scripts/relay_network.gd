extends RefCounted
## The signal boxes are a shared route between scavengers. Commit at an
## opened container only. Trust is settled on return, never on opening a UI.
const REQUESTS := [
	["water","屋里还剩两个人。能留一份水吗？"],
	["raw_food","今天的饭已经分完了。请留一份杂粮。"],
	["fuel","电台快没电了。需要一份燃料。"],
	["medicine","守夜的人受了伤。能留一份药吗？"],
	["materials","门就要坏了。需要一份材料。"],
]
const MAX_CALLS := 3
var calls := 0
var last_night := 0
var pending := ""

func site(night: int) -> int:
	return (maxi(1,night)-1) % 3

func request(night: int) -> Array:
	return REQUESTS[(maxi(1,night)-1) % REQUESTS.size()]

func at_box(g: Node2D) -> bool:
	var f: ExpeditionState = g.expedition
	var index := site(g.cycle.night_day)
	return g.cycle.phase=="scavenge" and f.active and f.loot_site==index and f.discovered.has(index) and f.site_in_range(index) and g.survivors[f.actor_id].health>0

func available(g: Node2D,action: String) -> bool:
	if not at_box(g) or g.cycle.night_day <= last_night or g.paused: return false
	var f: ExpeditionState = g.expedition
	match action:
		"give": return f.bag[request(g.cycle.night_day)[0]] >= 1 and calls < MAX_CALLS
		"strip": return f.room_for("materials") >= 2
	return false

func decide(g: Node2D,action: String) -> bool:
	if not available(g,action): return false
	var f: ExpeditionState = g.expedition
	var region: Dictionary = g.districts.regions[f.location_id]
	last_night = g.cycle.night_day
	pending = action
	if action == "give":
		f.bag[request(last_night)[0]] -= 1
		region["heat"] = maxf(0,region["heat"]-8)
		f.feedback = "物资已留下。活着带回接应暗号。"
		g.game_audio.foley_cue("latch",.6,true)
	else:
		f.bag["materials"] += 2
		f.noise_burst = 100
		region["heat"] = minf(100,region["heat"]+16)
		calls = maxi(0,calls-1)
		f.feedback = "拆下材料2。街区压力上升，失去一次已有接应。"
		g.game_audio.foley_cue("hammer",.85,true)
	g._log(f.feedback)
	return true

func can_call(g: Node2D) -> bool:
	var f: ExpeditionState = g.expedition
	return calls > 0 and f.active and g.cycle.phase=="scavenge" and not g.paused and not g._loot_open and f.loot_site<0 and f.decoys.size()<3 and f.lure_cooldown<=0 and f.climb_target<0 and f.interior.action.is_empty() and not f.stepping()

func call_allies(g: Node2D) -> bool:
	if not can_call(g): return false
	var f: ExpeditionState = g.expedition
	calls -= 1
	# Ask the lookouts to ring a remote alarm behind the nearest pursuer.
	# It uses real hearing, route finding and the existing lure resistance.
	var destination := clampf(f.player_x+f.facing*215,90 if f.floor_level==0 else f.upper_left(),f.right_edge(f.floor_level))
	f.decoys.append({"x":destination,"floor":f.floor_level,"remaining":18.0})
	f.lure_cooldown = 3
	g.game_audio.foley_cue("latch",.85,true)
	g.compact.notice("接应已到 · 前方声源持续18秒，被看到仍会被追击。")
	return true

func finish(g: Node2D,survived: bool) -> String:
	var action := pending
	pending = ""
	if action.is_empty(): return ""
	if action == "strip": return "拆了互助箱，街区压力上升。材料要带回才算入库。"
	if not survived: return "留给邻里的物资已送到。没有人带回暗号。"
	calls = mini(MAX_CALLS,calls+1)
	for actor: Survivor in g.survivors:
		if actor.health>0: actor.person.morale = minf(100,actor.person.morale+4)
	return "邻里收到了%s。全队心境+4。下次外出按 C 呼叫接应，还可用%d次。" % [ShelterInventory.NAMES[request(last_night)[0]],calls]

func snapshot() -> Dictionary:
	return {"last":last_night,"calls":calls,"pending":pending}

func restore(data: Dictionary) -> void:
	last_night = int(data.get("last",0))
	calls = int(data.get("calls",0))
	pending = str(data.get("pending",""))

static func validate(data: Variant,world: Dictionary) -> String:
	if not CharacterState.keys(data,["last","calls","pending"]): return "互助记录无效"
	var campaign: Dictionary = world["campaign"]
	var night := int(campaign["night_day"])
	var field: Dictionary = world["expedition"]
	if not CharacterState.integer(data["last"],1,night) or not CharacterState.integer(data["calls"],0,MAX_CALLS): return "互助次数无效"
	if data["calls"]>data["last"] or not data["pending"] in ["","give","strip"]: return "互助状态无效"
	if not str(data["pending"]).is_empty():
		if not field["active"] or data["last"]!=night or not field["discovered"].any(func(index):return int(index)==(night-1)%3): return "互助地点无效"
		if data["calls"]>=MAX_CALLS or data["calls"]>=night: return "接应次数无效"
	elif field["active"] and data["last"]==night: return "缺少互助结果"
	return ""
