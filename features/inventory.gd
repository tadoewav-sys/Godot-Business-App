extends "res://ui/page.gd"
var query = ""
var state = 0
var listing
var history_page = 0
var history_id = 0
var page_index = 0

func render():
	var actions = heading("Inventory","Products, stock levels and unit costs")
	U.button(actions,"Stock history",history.bind(0),"secondary","history")
	U.button(actions,"Add product",add_product,"primary","plus")
	var active = 0
	var low = 0
	var out = 0
	var value = 0
	for p in d.products:
		value += V.round_div(p.qty*p.cost,1000)
		if p.archived:
			continue
		active += 1
		if p.qty<=0:
			out += 1
		elif p.qty<=p.low:
			low += 1
	var h = U.row(body,14)
	summary_card(h,"Active products",str(active),str(d.products.size()-active)+" archived","package",U.BLUE,U.PALE)
	summary_card(h,"Low stock",str(low),"Needs restocking","triangle-alert",U.ORANGE,U.PEACH)
	summary_card(h,"Out of stock",str(out),"Zero or negative stock","circle-alert",U.RED,U.ROSE)
	summary_card(h,"Total value",cash(value),"Includes archived items","boxes",U.GREEN,U.MINT)
	var box = U.card(body,18,12)
	var filters = U.row(box)
	var search = search_field(filters,"Search by name, SKU, barcode or category")
	search.text = query
	search.text_changed.connect(func(t):
		query = t
		page_index = 0
		draw_list())
	var options = U.select(filters,["All active","Low & out of stock","Out of stock","Archived"],"",184)
	options.select(state)
	options.item_selected.connect(func(i):
		state = i
		page_index = 0
		draw_list())
	U.button(filters,"Export CSV",export_csv,"secondary","download")
	listing = U.col(box,0)
	draw_list()

func show_low():
	state = 1
	app.refresh()

func filtered():
	var result = []
	for p in d.products:
		if (state==3)!=p.archived or (state==1 and p.qty>p.low) or (state==2 and p.qty>0):
			continue
		if query.strip_edges() and (p.name+" "+p.sku+" "+p.category).findn(query.strip_edges())<0:
			continue
		result.append(p)
	return result

func draw_list():
	U.clear(listing)
	var products = filtered()
	if not products:
		U.empty(listing,"No matching products" if d.products else "Add your first product","Try another search or filter." if d.products else "Start with a name, a SKU and the quantity you have on hand.","package-open")
		return
	var widths = [1.7,1.05,1.0,1.08,1.2]
	U.table(listing,["Product / SKU","Category","Price / unit","On hand","Status"],widths,146)
	page_index = mini(page_index,floori((products.size()-1)/30.0))
	for p in products.slice(page_index*30,page_index*30+30):
		var a = U.record(listing,[
			func(box):
				U.cell(box,p.name,1,U.INK,600)
				U.cell(box,p.sku,1,U.MUTED,450,12),
			p.category,cash(p.price)+" / "+p.unit,V.qty(p.qty)+" "+p.unit,stock_badge.bind(p)
		],widths,146,62)
		if not p.archived:
			U.button(a,"",adjust.bind(p.id),"link","package-plus","Receive or adjust stock")
		U.button(a,"",history.bind(p.id),"ghost","history","View stock history")
		U.button(a,"",edit_product.bind(p),"ghost","pencil","Edit product")
		U.button(a,"",archive.bind(p),"ghost" if p.archived else "remove","archive-restore" if p.archived else "archive","Reactivate" if p.archived else "Archive product")
		U.line(listing)
	pager(listing,products.size(),page_index,30,func(n):
		page_index = n
		draw_list()
		app.scroll.scroll_vertical = 0)

func add_product():
	edit_product({})

func edit_product(p):
	var is_new = p.is_empty()
	var area = app.dialog("Add product" if is_new else "Edit product",620,505)
	var grid = U.grid(area)
	var title = U.field(grid,"Product name",p.get("name",""),"e.g. House blend")
	var sku = U.field(grid,"SKU or barcode",p.get("sku",""),"Unique code")
	var cat = U.field(grid,"Category",p.get("category",""),"e.g. Coffee",60)
	var unit = U.choice(grid,"Unit",d.settings.units,p.get("unit","each"))
	var fractional = U.check(area,"Allow fractional quantities (up to 3 decimals)",p.get("fractional",false))
	if is_new:
		unit.item_selected.connect(func(_i): fractional.button_pressed = unit.text!="each")
	var numbers = U.grid(area)
	var price = U.field(numbers,"Selling price per unit","" if is_new else V.decimal(p.price),"0.00")
	var cost = U.field(numbers,"Cost per unit","" if is_new else V.decimal(p.cost),"0.00")
	var stock = U.field(numbers,"Opening stock" if is_new else "On hand · use stock adjustments",V.qty(p.get("qty",0)))
	stock.editable = is_new
	var low = U.field(numbers,"Low-stock threshold",V.qty(p.get("low",0)))
	var notes = U.field(area,"Notes (optional)",p.get("notes",""),"Supplier, location or other details",500)
	U.paragraph(area,"Add custom units in Settings. Once stock moves, its unit and precision are fixed.",13)
	app.footer("Add product" if is_new else "Save changes",func():
		var item = {"name":title.text,"sku":sku.text,"category":cat.text,"unit":unit.text,
			"fractional":fractional.button_pressed,"price":V.parse(price.text),"cost":V.parse(cost.text),
			"qty":V.parse(stock.text,3),"low":V.parse(low.text,3),"notes":notes.text}
		var err = db.product(p.get("id",0),item)
		if not err and is_new:
			query = ""
			state = 0
		app.finish(err,"Product saved."))
	title.grab_focus()

func archive(p):
	var verb = "Reactivate" if p.archived else "Archive"
	app.confirm(verb+" product?",p.name+(" will be available for sale again." if p.archived else " will be removed from checkout. Its stock value, returns and activity will be retained."),func():
		var err = db.archive(p.id,not p.archived)
		if not err:
			app.cart.erase(p.id)
		app.finish(err,"Product updated."),verb,not p.archived)

func adjust(id):
	var p = V.find(d.products,id)
	var area = app.dialog("Receive or adjust stock",535,370)
	U.paragraph(area,p.name+"   ·   "+V.qty(p.qty)+" "+p.unit+" on hand",15,U.INK)
	var fields = U.grid(area)
	var kind = U.choice(fields,"Change type",["Purchase","Adjustment"])
	var date = U.field(fields,"Date",V.today())
	var qty = U.field(fields,"Quantity change","","e.g. 5")
	var cost = U.field(fields,"Cost per unit",V.decimal(p.cost))
	var notes = U.field(area,"Notes (optional)","","Supplier or reason",500)
	var info = U.paragraph(area,"Purchases update unit cost for the entire stock balance. They are not counted as operating expenses.",13)
	kind.item_selected.connect(func(i):
		info.text = "Use a minus sign to remove stock. The cost is for the log only." if i else "Purchases update unit cost for the entire stock balance. They are not counted as operating expenses.")
	app.footer("Save movement",func(): app.finish(db.adjust(id,kind.text,V.parse(qty.text,3,true),V.parse(cost.text),date.text,notes.text),"Stock updated."))

func history(id):
	history_page = 0
	history_id = id
	draw_history()

func draw_history():
	var area = app.dialog("Stock history",790,460)
	var moves = d.moves.filter(func(m): return not history_id or m.product==history_id)
	moves.reverse()
	if not moves:
		U.empty(area,"No stock changes","Opening balances, purchases, sales and returns will appear here.")
	else:
		var box = U.col(area,0)
		var widths = [1.1,1.3,1.2,1.05,1,1.6]
		U.table(box,["Date","Product","Type","Change","Unit cost","Notes"],widths)
		for m in moves.slice(history_page*8,history_page*8+8):
			var p = V.find(d.products,m.product)
			U.record(box,[m.date,p.name,m.kind,("+" if m.qty>0 else "")+V.qty(m.qty)+" "+p.unit,cash(m.cost),m.notes],widths)
			U.line(box)
		pager(area,moves.size(),history_page,8,func(n):
			history_page = n
			draw_history())
	app.footer("Done",app.close_dialog,"primary","","")

func export_csv():
	export_file("inventory",Files.inventory(filtered()))
