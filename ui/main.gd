extends Control
const U = preload("res://ui/widgets.gd")
const Ledger = preload("res://core/ledger.gd")
const V = preload("res://core/values.gd")
const DIALOG = preload("res://scenes/dialog.tscn")
const NAV = [
	["dashboard","Dashboard","layout-dashboard"],
	["pos","Point of sale","shopping-cart"],
	["inventory","Inventory","package"],
	["sales","Sales & returns","receipt-text"],
	["expenses","Budget & expenses","wallet"],
	["team","Employees","users"],
	["reports","Reports","chart-no-axes-combined"],
	["settings","Settings","settings"],
]
var real_db
var shell
var compact = false
var modal_area
var dialog_height = 0
var db
var page
var current = ""
var sidebar
var body
var scroll
var modal
var dialog_error
var dialog_actions
var modal_submit
var toast
var cart = {}
var cashier = 0
var discount = "0"
var order_token = ""
var nav_buttons = {}
var last_day = ""

func _ready():
	if not db:
		db = Ledger.new()
	get_window().min_size = Vector2i(1060,620)
	if DisplayServer.get_name()!="headless" and not get_window().is_embedded():
		var usable = DisplayServer.screen_get_usable_rect(get_window().current_screen)
		if size.x>usable.size.x or size.y+50>usable.size.y:
			get_window().mode = Window.MODE_MAXIMIZED
	theme = U.theme()
	var background = ColorRect.new()
	background.color = U.CANVAS
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var h = U.row(self,0)
	shell = h
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sidebar = U.panel(h,U.NAV,16,0,Color.TRANSPARENT,22)
	sidebar.custom_minimum_size.x = 224
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	U.fill(scroll)
	h.add_child(scroll)
	var margin = MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,28)
	U.fill(margin)
	scroll.add_child(margin)
	body = U.col(margin,20)
	last_day = V.today()
	var timer = Timer.new()
	timer.wait_time = 30
	add_child(timer)
	timer.timeout.connect(func():
		if V.today()!=last_day and not modal:
			last_day = V.today()
			if current=="dashboard":
				refresh())
	timer.start()
	resized.connect(resize_layout)
	go("dashboard")

func resize_layout():
	if (size.y<770)!=compact and sidebar:
		build_sidebar()
	if is_instance_valid(modal_area):
		modal_area.custom_minimum_size.y = mini(dialog_height,int(size.y)-240)

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_cancel") and modal:
		close_dialog()
		get_viewport().set_input_as_handled()

func build_sidebar():
	compact = size.y<770
	sidebar.add_theme_stylebox_override("panel",U.style(U.NAV,0,16,Color.TRANSPARENT,13 if compact else 22))
	U.clear(sidebar)
	nav_buttons.clear()
	var nav_scroll = ScrollContainer.new()
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.follow_focus = true
	sidebar.add_child(nav_scroll)
	var box = U.fill(U.col(nav_scroll,2 if compact else 5))
	box.size_flags_vertical = SIZE_EXPAND_FILL
	var logo = U.row(box,11)
	U.space(logo,1)
	U.icon(logo,"logo",U.WHITE,35)
	U.label(logo,"Tallydesk",23,U.WHITE,720)
	U.space(box,0,12 if compact else 25)
	for item in NAV:
		if item[0] in ["dashboard","expenses"]:
			if item[0]=="expenses":
				U.space(box,0,6 if compact else 15)
			var tag = U.row(box,0)
			U.space(tag,13)
			U.label(tag,"WORKSPACE" if item[0]=="dashboard" else "MANAGEMENT",11,Color("8295b6"),650)
			U.space(box,0,1)
		if item[0]=="settings":
			var gap = U.space(box)
			if real_db:
				U.button(box,"Exit sample shop",toggle_sample,"nav","arrow-left")
			gap.size_flags_vertical = SIZE_EXPAND_FILL
			U.button(box,"Formula guide",help_panel,"nav","circle-help")
		nav_buttons[item[0]] = U.button(box,item[1],go.bind(item[0]),"active" if current==item[0] else "nav",item[2])
	if compact:
		for node in box.get_children():
			if node is Button:
				node.custom_minimum_size.y = 38
	U.space(box,0,4 if compact else 8)
	U.line(box).color = Color("2c3b57")
	U.space(box,0,5 if compact else 10)
	var profile = U.row(box,10)
	U.space(profile,1)
	U.tile(profile,"store",Color("ccdaff"),Color("2a3c60"),35)
	var labels = U.fill(U.col(profile,3))
	U.label(labels,db.data.settings.name,14,U.WHITE,600,true)
	var status = U.row(labels,5)
	U.icon(status,"circle-alert" if db.disk.locked else "circle-check",Color("f9ba74") if db.disk.locked else Color("47d5ac"),13)
	U.label(status,"Read only" if db.disk.locked else "Saved locally",12,Color("b0bfd7"))

func go(key,action=""):
	current = key
	page = load("res://features/"+key+".gd").new()
	page.app = self
	page.db = db
	scroll.scroll_vertical = 0
	refresh()
	if action:
		page.call(action)

func refresh():
	close_dialog()
	U.clear(body)
	build_sidebar()
	page.body = body
	page.d = db.data
	if db.disk.warning:
		U.paragraph(U.panel(body,U.PEACH,12,8),db.disk.warning,14,U.ORANGE)
	page.render()

func close_dialog():
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	modal_area = null
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	dialog_error = null
	modal_submit = null
	dialog_actions = null

func dialog(title,width=540,height=420):
	close_dialog()
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = DIALOG.instantiate()
	add_child(modal)
	var stack = modal.get_node("Center/Surface/Stack")
	stack.get_parent().add_theme_stylebox_override("panel",U.style(U.WHITE,16,24))
	var h = U.row(stack)
	U.label(h,title,21,U.INK,680,true)
	U.button(h,"",close_dialog,"ghost","x","Close")
	var area = ScrollContainer.new()
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.follow_focus = true
	modal_area = area
	dialog_height = height
	area.custom_minimum_size = Vector2(mini(width-48,int(size.x)-90),mini(height,int(size.y)-240))
	stack.add_child(area)
	var content = U.fill(U.col(area,14))
	dialog_error = U.paragraph(stack,"",13,U.RED)
	dialog_error.hide()
	dialog_actions = U.row(stack)
	dialog_actions.alignment = BoxContainer.ALIGNMENT_END
	return content

func footer(label,action:Callable,kind="primary",icon="",cancel="Cancel"):
	if cancel:
		U.button(dialog_actions,cancel,close_dialog)
	modal_submit = U.button(dialog_actions,label,action,kind,icon)

func confirm(title,message,action:Callable,label="Confirm",danger=false):
	var area = dialog(title,510,102)
	U.paragraph(area,message,15,U.INK)
	footer(label,action,"danger" if danger else "primary")

func error(message):
	if dialog_error:
		dialog_error.text = message
		dialog_error.show()
	else:
		notify(message,true)

func finish(result,message):
	if result:
		error(result)
		return false
	refresh()
	notify(message)
	return true

func notify(message,bad=false):
	if is_instance_valid(toast):
		toast.queue_free()
	var t = U.panel(self,U.RED if bad else U.NAV,16,10,Color.TRANSPARENT,12)
	t.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	toast = t
	var h = U.row(t)
	U.icon(h,"circle-alert" if bad else "circle-check",U.WHITE)
	var l = U.paragraph(h,message,14,U.WHITE)
	l.custom_minimum_size.x = 350
	t.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_MINSIZE,22)
	t.grow_horizontal = GROW_DIRECTION_BOTH
	t.grow_vertical = GROW_DIRECTION_BEGIN
	get_tree().create_timer(4.2).timeout.connect(func():
		if is_instance_valid(t):
			t.queue_free())

func help_panel():
	var box = dialog("Formula guide",650,470)
	for pair in [
		["Sales revenue","Selling price × quantity, less discounts and returns. Tax is excluded. Sales are dated at checkout and returns on the day they are recorded."],
		["Checkout total","Subtotal − percentage discount + tax on the discounted subtotal. Each line rounds to cents. Tax and discount round once per order."],
		["Cost of goods sold (COGS)","Quantity sold × unit cost at checkout. Returns reverse the original cost. Buying stock changes inventory and does not count as an operating expense."],
		["Gross and net profit","Gross profit = revenue − COGS. Estimated net profit = gross profit − recorded operating expenses. Neither figure measures cash on hand."],
		["Inventory value","Stock quantity × latest unit cost for each product, including archived and negative balances. A purchase replaces the current cost. Adjustments do not change it."],
		["Budgets and shares","Remaining budget = monthly limit − expenses in that category. Sharing uses a percentage of positive gross or net profit. It is an estimate and creates no payments or expenses."]]:
		U.label(box,pair[0],15,U.INK,630)
		U.paragraph(box,pair[1])
	footer("Done",close_dialog,"primary","","")

func toggle_sample():
	if not cart.is_empty():
		error("Complete or clear the current cart before switching shops.")
		return
	if real_db:
		db = real_db
		real_db = null
	else:
		var sample = Ledger.new("user://sample.json")
		if sample.data.products.is_empty():
			var err = preload("res://core/sample.gd").populate(sample)
			if err:
				error(err)
				return
		real_db = db
		db = sample
	cashier = 0
	discount = "0"
	order_token = ""
	go("dashboard")

func open_folder(folder):
	var directory = ProjectSettings.globalize_path("user://"+folder)
	if DirAccess.make_dir_recursive_absolute(directory)!=OK or OS.shell_open(directory)!=OK:
		error("Open this folder manually: "+directory)
