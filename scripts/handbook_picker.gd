extends Button
## Keep the list inside the handbook viewport. Nesting a PopupMenu under
## AcceptDialog otherwise registers the same window focus handlers twice.
signal item_selected(index: int)
var names: Array[String] = []
var metadata: Array = []
var hints: Array[String] = []
var ids: Array[int] = []
var locked: Array[bool] = []
var item_count: int:
	get: return names.size()
var selected := -1
var choices: Array[Button] = []
var layer: CanvasLayer

func _ready() -> void:
	GameUi.button(self)
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	custom_minimum_size = Vector2(104,32)
	add_theme_font_size_override("font_size",16)
	pressed.connect(_open)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): _close())
	get_window().visibility_changed.connect(_close)

func clear() -> void:
	_close()
	names.clear()
	metadata.clear()
	hints.clear()
	ids.clear()
	locked.clear()
	select(-1)

func is_item_disabled(index: int) -> bool:
	return locked[index]

func set_item_disabled(index: int,value: bool) -> void:
	locked[index]=value
	if choices.size()>index: choices[index].disabled=value

func set_item_tooltip(index: int,value: String) -> void:
	hints[index]=value

func get_item_id(index: int) -> int:
	return ids[index]

func get_focused_item() -> int:
	return choices.find(get_viewport().gui_get_focus_owner())

func add_item(label: String,id: int=-1) -> void:
	ids.append(id if id>=0 else item_count)
	hints.append("")
	locked.append(false)
	names.append(label)
	metadata.append(null)
	if selected<0: select(0)

func set_item_metadata(index: int,value: Variant) -> void:
	metadata[index]=value

func get_item_metadata(index: int) -> Variant:
	return metadata[index] if index>=0 and index<item_count else null

func select(index: int) -> void:
	selected=index if index>=0 and index<item_count else -1
	text=">  "+names[selected] if selected>=0 else ""

func _open() -> void:
	if is_instance_valid(layer) or disabled or item_count==0:return
	layer=CanvasLayer.new()
	layer.layer=64
	add_child(layer)
	var backdrop:=ColorRect.new()
	backdrop.color=Color(.02,.04,.05,.54)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			backdrop.accept_event()
			_close())
	var panel:=PanelContainer.new()
	panel.theme=GameUi.theme()
	panel.add_theme_stylebox_override("panel",GameUi.box(GameUi.PANEL,GameUi.ACCENT))
	backdrop.add_child(panel)
	var list:=VBoxContainer.new()
	list.add_theme_constant_override("separation",2)
	panel.add_child(list)
	for i in range(item_count):
		var row:=Button.new()
		row.text=names[i]
		row.disabled=locked[i]
		row.tooltip_text=hints[i]
		GameUi.button(row)
		GameUi.tab(row,i==selected)
		row.custom_minimum_size=Vector2(0,38)
		row.pressed.connect(_choose.bind(i))
		list.add_child(row)
		choices.append(row)
	var extent:=panel.get_combined_minimum_size()
	extent.x=maxf(size.x,extent.x)
	var rect:=get_global_rect()
	var bounds:=get_viewport_rect().size
	panel.size=extent
	panel.position=Vector2(clampf(rect.position.x,4,bounds.x-extent.x-4),clampf(rect.end.y,4,bounds.y-extent.y-4))
	choices[maxi(selected,0)].grab_focus()

func _choose(index: int) -> void:
	if not is_instance_valid(layer) or locked[index]:return
	_close()
	select(index)
	item_selected.emit(index)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(layer) or not event is InputEventKey or not event.pressed:return
	var focus:=get_focused_item()
	match event.physical_keycode:
		KEY_ESCAPE:_close()
		KEY_UP,KEY_DOWN:
			var direction := -1 if event.physical_keycode==KEY_UP else 1
			for i in range(1,item_count+1):
				var next := posmod(focus+i*direction,item_count)
				if not locked[next]:
					choices[next].grab_focus()
					break
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if focus>=0 and not event.echo:_choose(focus)
		_:return
	get_viewport().set_input_as_handled()

func _close() -> void:
	if not is_instance_valid(layer):return
	layer.hide()
	layer.queue_free()
	layer=null
	choices.clear()
	if is_visible_in_tree() and get_window().visible and not disabled:grab_focus()
