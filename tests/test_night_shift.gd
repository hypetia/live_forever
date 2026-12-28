extends "res://tests/test_tactical_campaign.gd"

func _run() -> void:
	var g := trip(false)
	var f: ExpeditionState = g.expedition
	var a: Survivor = g.survivors[f.actor_id]
	var rival: Dictionary = f.enemies[0]
	f.player_x = 300.0
	f.facing = 1
	var fatigue := a.fatigue
	expect(f.backstep(a), "a clear lane accepts the dodge")
	expect(not f.backstep(a) and not f.attack(a), "no chained dodge or mid-step strike")
	f.tick(.065,a,{"axis":1})
	expect(f.player_x < 300 and f.player_x > 204 and f.facing==1,"step moves backwards without turning")
	expect(is_equal_approx(a.fatigue,fatigue+4) and f.invulnerable==0, "physical effort without invulnerability")
	var saved := SaveSystem.capture(g)
	valid(g,"mid-step save")
	var corrupted := saved.duplicate(true)
	corrupted["expedition"]["step_recovery"] = 100
	expect(not SaveSystem.validate(corrupted).is_empty(),"reject forged timer")
	var copy := fresh()
	expect(SaveSystem.apply_state(copy,saved).is_empty(),"restore in motion")
	for i in range(14):
		f.tick(.012,a,{})
		copy.expedition.tick(.012,copy.survivors[f.actor_id],{})
	expect(is_equal_approx(f.player_x,204) and not f.stepping(),"96 units of travel")
	expect(f.snapshot()==copy.expedition.snapshot(),"restored step finishes identically")
	copy.free()
	f.step_recovery = 0
	f.player_x = float(InteriorState.layout("street")[0]["x"])+56
	var wall := f.player_x-56
	expect(f.backstep(a),"begin near a closed door")
	f.tick(.23,a,{})
	expect(f.player_x>=wall+17.99,"never cross a door")
	f.step_recovery = 0
	expect(not f.backstep(a),"preserve effort when already against a wall")
	f.player_x = 120
	f.facing = 1
	f._exit_interact_held = true
	rival["x"]=155.0
	rival["direction"]=-1.0
	rival["mode"]="windup"
	rival["timer"]=.1
	var health := a.health
	f.tick(.12,a,{"interact":true})
	expect(a.health<health,"held interact in the exit cannot freeze a bite")
	g.free()
	g=trip()
	f=g.expedition
	a=g.survivors[f.actor_id]
	f.player_x=300
	var results := []
	for controls in [{"sneak":true},{},{"sprint":true}]:
		f._reset_search()
		f.noise_burst=0
		controls["interact"]=true
		f.tick(.1,a,controls)
		results.append([f.noise_burst,f.search_progress])
	expect(results[0][0]<results[1][0] and results[1][0]<results[2][0],"noise ordering")
	expect(results[0][1]<results[1][1] and results[1][1]<results[2][1],"speed ordering")
	f.elapsed = 12.0
	expect(f.siren_active() and is_equal_approx(f.audible_noise(),30),"mask starts at 12 seconds")
	f.elapsed = 18.0
	expect(not f.siren_active() and f.audible_noise()==100,"mask ends at 18 seconds")
	f.attack_cooldown=.17
	expect(not f.request_attack(a),"reject early input outside buffer")
	f.attack_cooldown=.13
	expect(f.request_attack(a) and f.request_attack(a),"coalesce presses")
	f.tick(.14,a,{})
	expect(f.attack_buffer==0 and f.attack_cooldown>0,"buffer commits one attack")
	f.tick(1,a,{})
	expect(f.attack_cooldown==0,"no second attack")
	g.free()
	_relay()
	_rig()
	_sight_and_contact()
	_equipment()
	print("NIGHT SHIFT RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func _relay() -> void:
	var g := trip()
	var f: ExpeditionState = g.expedition
	var network = g.director.relay
	var a: Survivor = g.survivors[f.actor_id]
	expect(not network.decide(g,"strip"),"no remote salvage")
	f.player_x=300
	f._search(5,a)
	g._process(0)
	expect(g._loot_open and network.at_box(g),"first-night request at the real first container")
	expect(not network.decide(g,"give"),"cannot donate home stock remotely")
	expect(f.take_loot("water",1,a)==1,"take real water")
	expect(network.decide(g,"give") and f.bag["water"]==0 and network.calls==0,"donation consumes cargo, reward waits for safe return")
	expect(not network.decide(g,"strip"),"cannot dismantle after helping")
	var store := SaveSystem.new()
	store.path="user://relay-mid.json"
	valid(g,"pending box")
	var result := store.write_state(g)
	expect(result["ok"],"real disk save while holding the code "+str(result))
	var loaded := store.read_state()
	expect(loaded["ok"],"read JSON with a pending donation")
	if not loaded["ok"]:
		g.free()
		return
	var copy := fresh()
	expect(SaveSystem.apply_state(copy,loaded["data"]).is_empty(),"restore pending choice")
	expect(not copy.director.relay.decide(copy,"strip"),"no second choice after load")
	copy.expedition._finish(false)
	expect(copy.director.relay.calls==0,"death loses the code")
	copy.free()
	g.close_loot()
	f.player_x=110
	expect(f.confirm_retreat(-1),"real extraction")
	expect(network.calls==1 and network.pending.is_empty(),"safe return earns one call")
	valid(g,"dawn after help")
	g.begin_day()
	g.end_day()
	expect(g.start_expedition(),"second departure")
	expect(network.call_allies(g) and network.calls==0 and g.expedition.decoys.size()==1,"a real lure spends exactly one call")
	expect(not network.call_allies(g),"no free repeats")
	valid(g,"second-night lure")
	g.free()
	g=trip()
	f=g.expedition
	a=g.survivors[f.actor_id]
	f.player_x=300
	f._search(5,a)
	g._process(0)
	network=g.director.relay
	var before: int = f.bag["materials"]
	expect(network.decide(g,"strip") and not network.decide(g,"strip"),"single salvage")
	expect(f.bag["materials"]==before+2 and f.noise_burst==100 and g.districts.regions["street"]["heat"]>=16,"salvage adds real cargo, district heat and noise")
	valid(g,"salvaged box")
	var corrupted := SaveSystem.capture(g)
	corrupted["director"]["relay"]["calls"]=4
	expect(not SaveSystem.validate(corrupted).is_empty(),"reject forged assistance")
	g.free()

func _rig() -> void:
	for id in PeopleCatalog.DATA.keys()+EnemyCatalog.TYPES.keys():
		var bounded := true
		var binding := ActorVisual._binding(id)
		for uv in binding["uvs"]:
			if uv.x<0 or uv.x>1 or uv.y<0 or uv.y>1: bounded=false
		for mode in ["walk","run","backstep","attack","search","sneak","climb"]:
			for direction in [-1,1]:
				var pose := ActorVisual.remap(CharacterMotion.pose(mode,1.45,.53,direction))
				var v := ActorVisual.deformed_vertices(id,pose)
				# The head cannot separate above the top of the chest.
				if v[11*16+12].y < minf(v[9*16].y,v[9*16+3].y)-.2: bounded=false
				if binding["uvs"].size()!=v.size():bounded=false
		expect(bounded,"atlas and neck continuity "+id)

func _sight_and_contact() -> void:
	var game := trip(false)
	var field: ExpeditionState = game.expedition
	var actor: Survivor = game.survivors[field.actor_id]
	var wall := float(InteriorState.layout("street")[0]["x"])
	var enemy: Dictionary = field.enemies[0]
	field.player_x=wall-65
	field.facing=1
	enemy["x"]=wall-30
	enemy["direction"]=-1.0
	var hp := int(enemy["hp"])
	var door := float(field.interior.doors[0]["hp"])
	expect(field.sees_player(enemy),"clear sight in the room")
	field._resolve_attack(actor)
	expect(enemy["hp"]<hp and field.interior.doors[0]["hp"]==door,"enemy before door takes the hit")
	enemy["x"]=wall+35
	field.player_x=wall-25
	hp=int(enemy["hp"])
	expect(not field.sees_player(enemy),"no sight through a closed intact door")
	field._resolve_attack(actor)
	expect(enemy["hp"]==hp and field.interior.doors[0]["hp"]<door,"door before enemy stops the strike")
	field.player_x=265
	enemy["x"]=365
	field.elapsed=2
	field.noise=40
	expect(field.hears_player(enemy),"nearby footsteps audible before siren")
	field.elapsed=12
	expect(not field.hears_player(enemy) and field.sees_player(enemy),"siren masks noise without hiding the player")
	game.free()

func _equipment() -> void:
	var game := fresh()
	game.end_day()
	var id: int = game.cycle.scavenger()
	var actor: Survivor = game.survivors[id]
	var blade := int(actor.weapon_item["id"])
	var stock: Dictionary = game.inventory.snapshot()
	game.expansion.complete_kit(game)
	expect(int(actor.weapon_item["id"])==blade and stock==game.inventory.snapshot(),"preserve working weapons and supply draft")
	actor.weapon_item["durability"]=0
	game.expansion.grant("spear")
	var other_id := int(game.survivors[0].weapon_item["id"])
	game.expansion.complete_kit(game)
	expect(actor.weapon_item["kind"]=="spear" and game.survivors[0].weapon_item["id"]==other_id,"replace broken gear without taking another weapon")
	var equipment: Dictionary = game.expansion.snapshot()
	game.expansion.complete_kit(game)
	expect(game.expansion.snapshot()==equipment and game.expansion.arm_defenders(game)==0,"repeat is idempotent and rack is not available outside defense")
	valid(game,"auto-equipped departure")
	game.free()
	game=fresh()
	game.simulation_time=1800
	game.cycle.seed=43
	game.enter_night_planning()
	game.cycle.roles.assign(["guard","guard","bed"])
	game.expansion.grant("spear")
	game.residence.security["gate"]=1
	game.residence.security["stakes"]=1
	expect(game.start_expedition() and game.siege.active,"defense preparation")
	expect(game.expansion.arm_defenders(game)==1 and game.survivors[1].weapon_item["kind"]=="spear","reserve goes to the unarmed defender")
	game.paused=false
	game.advance_simulation(5.1)
	expect(game.siege.enemies[0]["trapped"] and game.expansion.arm_defenders(game)==0,"stakes intercept once and rack locks in combat")
	valid(game,"defense after a reserve weapon")
	game.free()
