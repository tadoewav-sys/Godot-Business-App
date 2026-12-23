extends "res://ui/page.gd"
var search
var category
var results
var cart_area
var totals
var checkout_button
var index = 0
var busy = false
var quantities = {}

func render():
	var actions = heading("Point of sale","Scan a barcode or choose products to start an order")
	U.button(actions,"Sales history",app.go.bind("sales"),"secondary","history")
	var panes = U.row(body,16)
	var left = U.card(panes,18,13)
	left.get_parent().size_flags_stretch_ratio = 1.3
	var head = section(left,"Products")
	U.button(head,"Add product",app.go.bind("inventory","add_product"),"link","plus")
	search = search_field(left,"Search name, category or barcode")
	search.text_changed.connect(func(_value):
		index = 0
		browse())
	search.text_submitted.connect(scan)
	category = U.select(left,["All categories"]+categories())
	category.item_selected.connect(func(_v):
		index = 0
		browse())
	results = U.col(left,0)
	browse()
	var right = U.card(panes,18,12)
	var top = section(right,"Current sale")
	U.button(top,"Clear",clear_cart,"ghost","trash-2")
	if not V.find(d.employees,app.cashier):
		app.cashier = d.employees[0].id
	var person = U.choice(right,"Employee",people(),db.employee_name(app.cashier))
	person.item_selected.connect(func(i): app.cashier = staff_id(i))
	cart_area = U.col(right,10)
	var discount_row = U.row(right)
	U.cell(discount_row,"Order discount (%)",1,U.MUTED)
	var cut = U.edit(discount_row,app.discount,"0",90,6)
	cut.text_changed.connect(func(value):
		app.discount = value
		recalculate())
	totals = U.col(right,9)
	checkout_button = U.button(right,"Review sale",review,"primary","shopping-cart")
	checkout_button.custom_minimum_size.y = 46
	draw_cart()

func scan(code):
	for p in d.products:
		if not p.archived and p.sku.nocasecmp_to(code.strip_edges())==0:
			add_item(p.id)
			search.clear()
			browse()
			return
	app.error("No active product has this exact SKU or barcode.")

func browse():
	U.clear(results)
	var list = []
	var query = search.text.strip_edges()
	for p in d.products:
		if p.archived or (category.selected>0 and p.category!=category.text):
			continue
		if query and (p.name+" "+p.category+" "+p.sku).findn(query)<0:
			continue
		list.append(p)
	if not list:
		U.empty(results,"No products found","Add a product in Inventory or try a different search.","package-open")
		return
	for p in list.slice(index*10,index*10+10):
		var h = U.row(results,9)
		h.custom_minimum_size.y = 68
		U.tile(h,"box",U.BLUE,U.PALE,33)
		var left = U.fill(U.col(h,3))
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		U.cell(left,p.name,1,U.INK,610,14)
		U.cell(left,p.sku+"  ·  "+V.qty(p.qty)+" "+p.unit+" left",1,U.ORANGE if p.qty<=p.low else U.MUTED,470,12)
		U.label(h,cash(p.price)+" / "+p.unit,13,U.INK,580)
		var btn = U.button(h,"",add_item.bind(p.id),"tab","plus","Add "+p.name)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = p.qty<=0 and not d.settings.negative
		U.line(results)
	pager(results,list.size(),index,10,func(n):
		index = n
		browse()
		app.scroll.scroll_vertical = 0)

func add_item(id):
	var p = V.find(d.products,id)
	if not app.order_token:
		app.order_token = "%s-%s-%s" % [Time.get_unix_time_from_system(),d.next_id,Time.get_ticks_usec()]
	var old = maxi(0,app.cart.get(id,0))
	var qty = old+1000
	if p.fractional and old<p.qty and not d.settings.negative:
		qty = mini(p.qty,qty)
	quantities.erase(id)
	app.cart[id] = qty
	draw_cart()

func remove_item(id):
	app.cart.erase(id)
	quantities.erase(id)
	draw_cart()

func clear_cart():
	if app.cart:
		app.confirm("Clear this cart?","This will remove all items and reset the discount.",func():
			reset_order()
			app.refresh(),"Clear cart",true)

func reset_order():
	app.cart = {}
	app.discount = "0"
	app.order_token = ""
	quantities.clear()

func draw_cart():
	U.clear(cart_area)
	if not app.cart:
		U.empty(cart_area,"Your cart is empty","Select a product to add it here.","shopping-cart")
	for id in app.cart:
		var p = V.find(d.products,id)
		var h = U.row(cart_area,6)
		var text = U.fill(U.col(h,3))
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		U.cell(text,p.name,1,U.INK,610,14)
		U.cell(text,cash(p.price)+" / "+p.unit,1,U.MUTED,470,12)
		var q = U.edit(h,quantities.get(id,V.qty(app.cart[id])),"Qty",80,12)
		q.tooltip_text = "Quantity in "+p.unit+(" (up to 3 decimals)" if p.fractional else " (whole units)")
		U.label(h,p.unit if p.unit.length()<8 else p.unit.left(6)+"…",13,U.MUTED,470).tooltip_text = p.unit
		q.text_changed.connect(func(value):
			quantities[id] = value
			app.cart[id] = V.parse(value,3)
			recalculate())
		U.button(h,"",remove_item.bind(id),"remove","x","Remove "+p.name)
		U.line(cart_area)
	recalculate()

func recalculate():
	U.clear(totals)
	var bill = db.quote(app.cart,V.parse(app.discount))
	checkout_button.disabled = true
	if bill.has("error") and app.cart:
		U.paragraph(totals,bill.error,13,U.RED)
		return
	total(totals,"Subtotal",bill.get("subtotal",0))
	total(totals,"Discount",-bill.get("discount",0))
	total(totals,"Tax ("+V.decimal(d.settings.tax,2,true)+"%)",bill.get("tax",0))
	U.line(totals)
	total(totals,"Total",bill.get("total",0),true)
	if bill.get("stock_error",""):
		U.paragraph(totals,bill.stock_error,13,U.RED)
	else:
		checkout_button.disabled = not app.cart

func review():
	var bill = db.quote(app.cart,V.parse(app.discount))
	if bill.has("error") or bill.stock_error:
		recalculate()
		return
	var area = app.dialog("Review sale",535,375)
	U.label(area,"Employee   ·   "+db.employee_name(app.cashier),14,U.MUTED,550)
	receipt_lines(area,bill)
	U.paragraph(area,"Confirm after receiving payment. Tallydesk records the sale and updates stock.",13)
	app.footer("Complete sale",complete.bind(app.order_token),"primary","check","Back")

func complete(token):
	if busy or not token or token!=app.order_token:
		return
	busy = true
	var err = db.checkout(app.cart,app.cashier,V.parse(app.discount),token)
	busy = false
	if err:
		app.error(err)
		return
	reset_order()
	app.refresh()
	var sale = db.data.sales.back()
	var area = app.dialog("Sale complete",545,400)
	U.badge(area,"Recorded  ·  Stock updated")
	receipt_header(area,sale)
	receipt_lines(area,sale)
	U.button(app.dialog_actions,"Save receipt",save_receipt.bind(sale),"secondary","download")
	app.footer("New sale",app.close_dialog,"primary","plus","")
