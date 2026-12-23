extends RefCounted
## Shared controls. Layout widths are flexible except where an input needs a minimum.
const CARD = preload("res://scenes/card.tscn")
const FACE = preload("res://assets/fonts/Inter.ttf")
const INK = Color("15223b")
const MUTED = Color("64738b")
const SUBTLE = Color("8794aa")
const BORDER = Color("e2e7f0")
const CANVAS = Color("f4f6fb")
const WHITE = Color.WHITE
const NAV = Color("121e36")
const BLUE = Color("365ff0")
const GREEN = Color("098460")
const RED = Color("c43b50")
const ORANGE = Color("c16913")
const PURPLE = Color("8050d6")
const PALE = Color("edf2ff")
const MINT = Color("e5f8f0")
const PEACH = Color("fff1df")
const LILAC = Color("f2ecff")
const ROSE = Color("ffecef")
static var fonts = {}

static func font(weight=450):
	if not fonts.has(weight):
		var f = FontVariation.new()
		f.base_font = FACE
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):weight}
		fonts[weight] = f
	return fonts[weight]

static func style(color, radius=9, pad=0, border=Color.TRANSPARENT, y=-1):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if y>=0:
		s.content_margin_top = y
		s.content_margin_bottom = y
	if border.a>0:
		s.set_border_width_all(1)
		s.border_color = border
	return s

static func theme():
	var t = Theme.new()
	t.default_font = font()
	t.default_font_size = 14
	for type in ["LineEdit","TextEdit","OptionButton"]:
		t.set_color("font_color",type,INK)
		t.set_color("font_placeholder_color",type,SUBTLE)
		t.set_color("caret_color",type,BLUE)
		t.set_color("selection_color",type,Color("c6d7ff"))
		t.set_stylebox("normal",type,style(WHITE,8,12,Color("d6deea"),8))
		t.set_stylebox("focus",type,style(Color.TRANSPARENT,8,0,BLUE))
		t.set_stylebox("hover",type,style(PALE,8,12,BLUE,8))
		t.set_stylebox("pressed",type,style(PALE,8,12,BLUE,8))
		t.set_color("font_hover_color",type,BLUE)
		t.set_color("font_pressed_color",type,BLUE)
		t.set_color("font_focus_color",type,INK)
	t.set_stylebox("read_only","LineEdit",style(CANVAS,8,12,BORDER,8))
	t.set_color("font_uneditable_color","LineEdit",MUTED)
	t.set_color("font_color","CheckBox",INK)
	t.set_icon("checked","CheckBox",preload("res://assets/checked.svg"))
	t.set_icon("unchecked","CheckBox",preload("res://assets/unchecked.svg"))
	for key in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		t.set_color(key,"CheckBox",BLUE)
	t.set_stylebox("panel","PopupMenu",style(WHITE,8,6,BORDER))
	t.set_stylebox("hover","PopupMenu",style(PALE,5,6))
	t.set_constant("v_separation","PopupMenu",12)
	t.set_color("font_color","PopupMenu",INK)
	t.set_color("font_hover_color","PopupMenu",BLUE)
	t.set_stylebox("scroll","VScrollBar",style(Color.TRANSPARENT,3,4))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		t.set_stylebox(state,"VScrollBar",style(Color("c5cfe0"),4,4))
	return t

static func fill(control,ratio=1.0):
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_stretch_ratio = ratio
	return control

static func clear(parent):
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()

static func row(parent,gap=10):
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	parent.add_child(h)
	return h

static func col(parent,gap=10):
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

static func grid(parent,n=2,gap=14):
	var box = GridContainer.new()
	box.columns = n
	box.add_theme_constant_override("h_separation",gap)
	box.add_theme_constant_override("v_separation",gap)
	parent.add_child(box)
	return box

static func space(parent,width=0,height=0):
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(width,height)
	if width==0 and height==0:
		fill(spacer)
	parent.add_child(spacer)
	return spacer

static func panel(parent,bg=WHITE,pad=18,radius=14,border=BORDER,y=-1):
	var box = PanelContainer.new()
	box.add_theme_stylebox_override("panel",style(bg,radius,pad,border,y))
	parent.add_child(box)
	return box

static func card(parent,pad=20,gap=12,bg=WHITE):
	var box = CARD.instantiate()
	var s = style(bg,14,pad,BORDER)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0,2)
	s.shadow_color = Color(0.04,0.1,0.25,0.032)
	box.add_theme_stylebox_override("panel",s)
	parent.add_child(box)
	var inner = box.get_node("Content")
	inner.add_theme_constant_override("separation",gap)
	return inner

static func line(parent):
	var separator = ColorRect.new()
	separator.color = BORDER
	separator.custom_minimum_size.y = 1
	parent.add_child(separator)
	return separator

static func label(parent,value,size=14,color=INK,weight=450,clip=false):
	var l = Label.new()
	l.text = str(value)
	l.add_theme_font_override("font",font(weight))
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("line_spacing",3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if clip:
		fill(l)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = l.text
	parent.add_child(l)
	return l

static func paragraph(parent,value,size=14,color=MUTED):
	var l = label(parent,value,size,color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fill(l)
	return l

static func texture(key):
	return load("res://icon.svg" if key=="logo" else "res://assets/icons/"+key+".svg")

static func icon(parent,key,color=INK,size=18):
	var rect = TextureRect.new()
	rect.texture = texture(key)
	rect.modulate = color
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size,size)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

static func tile(parent,key,fg=BLUE,bg=PALE,size=36):
	var p = panel(parent,bg,0,10,Color.TRANSPARENT)
	p.custom_minimum_size = Vector2(size,size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var center = CenterContainer.new()
	p.add_child(center)
	icon(center,key,fg,int(size*0.54))
	return p

static func button(parent,value,action:Callable,kind="secondary",image="",tip=""):
	var b = Button.new()
	var bg = WHITE
	var fg = INK
	var hover = CANVAS
	var edge = Color("d8dfeb")
	var pad = 14
	var h = 40
	match kind:
		"primary":
			bg = BLUE
			hover = Color("244edb")
			fg = WHITE
			edge = Color.TRANSPARENT
		"danger":
			bg = RED
			hover = Color("ac2c45")
			fg = WHITE
			edge = Color.TRANSPARENT
		"active","nav":
			bg = BLUE if kind=="active" else Color.TRANSPARENT
			hover = Color("3a63f5") if kind=="active" else Color("20304f")
			edge = Color.TRANSPARENT
			fg = WHITE if kind=="active" else Color("b9c6dd")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			h = 44
		"tab":
			bg = PALE
			edge = Color.TRANSPARENT
			fg = BLUE
			hover = Color("dde7ff")
			h = 34
		"link","ghost","remove":
			bg = Color.TRANSPARENT
			edge = Color.TRANSPARENT
			hover = ROSE if kind=="remove" else PALE
			fg = {"link":BLUE,"remove":RED,"ghost":MUTED}[kind]
			pad = 6
			h = 32
	if value=="":
		pad = 7
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.text = value
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(h if value=="" else 0,h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font(560 if kind=="nav" else 610))
	b.add_theme_font_size_override("font_size",13 if h<40 else 14)
	for state in ["normal","pressed","hover","disabled"]:
		var base = bg if state=="normal" else hover
		if state=="disabled":
			base = Color("e9edf5")
		b.add_theme_stylebox_override(state,style(base,8,pad,edge,4))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,8,0,Color("91b4ff")))
	for attr in ["font","icon"]:
		for state in ["","_hover","_focus","_pressed","_hover_pressed","_disabled"]:
			if attr=="icon" and state=="":
				b.add_theme_color_override("icon_normal_color",fg)
			b.add_theme_color_override(attr+state+"_color",fg if state!="_disabled" else SUBTLE)
	if image:
		b.icon = texture(image)
		b.add_theme_constant_override("icon_max_width",19 if kind in ["nav","active"] else 17)
		b.add_theme_constant_override("h_separation",12 if kind in ["nav","active"] else 7)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func edit(parent,value="",placeholder="",width=0,length=100):
	var e = LineEdit.new()
	e.text = str(value)
	e.max_length = length
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(width,40)
	e.select_all_on_focus = true
	e.expand_to_text_length = false
	e.add_theme_constant_override("minimum_character_width",2)
	if width==0:
		fill(e)
	parent.add_child(e)
	return e

static func select(parent,options,selected="",width=0):
	var b = OptionButton.new()
	b.fit_to_longest_item = false
	b.clip_text = true
	b.custom_minimum_size = Vector2(width,40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("icon_normal_color",MUTED)
	for option in options:
		b.add_item(str(option))
		if str(option)==str(selected):
			b.select(b.item_count-1)
	if width==0:
		fill(b)
	parent.add_child(b)
	return b

static func check(parent,title,checked):
	var b = CheckBox.new()
	b.text = title
	b.button_pressed = checked
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b

static func field(parent,title,value="",hint="",length=100):
	var box = fill(col(parent,6))
	label(box,title,13,INK,570)
	return edit(box,value,hint,0,length)

static func choice(parent,title,options,selected=""):
	var box = fill(col(parent,6))
	label(box,title,13,INK,570)
	return select(box,options,selected)

static func badge(parent,title,fg=GREEN,bg=MINT):
	var p = panel(parent,bg,9,12,Color.TRANSPARENT,4)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label(p,title,12,fg,600)
	return p

static func empty(parent,title,subtitle,key="clipboard-list"):
	var box = col(parent,6)
	space(box,0,7)
	tile(box,key,MUTED,CANVAS,42)
	label(box,title,15,INK,620).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paragraph(box,subtitle,13).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	space(box,0,7)

static func cell(parent,value,ratio=1.0,color=INK,weight=470,size=14):
	var l = label(parent,value,size,color,weight,true)
	l.size_flags_stretch_ratio = ratio
	return l

static func table(parent,titles,widths,action_width=0):
	var h = row(parent,12)
	h.custom_minimum_size.y = 30
	for i in titles.size():
		cell(h,titles[i],widths[i],MUTED,560,12)
	if action_width:
		space(h,action_width)
	line(parent)

static func record(parent,values,widths,action_width=0,height=48):
	var h = row(parent,12)
	h.custom_minimum_size.y = height
	for i in values.size():
		var val = values[i]
		if val is Callable:
			var cell_box = fill(col(h,0),widths[i])
			cell_box.alignment = BoxContainer.ALIGNMENT_CENTER
			val.call(cell_box)
		else:
			cell(h,val,widths[i],INK if i==0 else MUTED,580 if i==0 else 460,13)
	if action_width:
		var actions = row(h,3)
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.custom_minimum_size.x = action_width
		actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return actions
	return h

static func progress(parent,portion,color=BLUE):
	var bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.value = clampf(portion*100,0,100)
	bar.add_theme_stylebox_override("background",style(Color("eff2f7"),4))
	bar.add_theme_stylebox_override("fill",style(color,4))
	parent.add_child(bar)
	return bar
