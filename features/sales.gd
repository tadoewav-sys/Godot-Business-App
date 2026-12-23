extends "res://ui/page.gd"
var query = ""
var person = 0
var kind = 0
var index = 0
var listing
var filtered = []

func render():
	var actions = heading("Sales & returns","Receipt history and returned items")
	U.button(actions,"Export CSV",export_sales,"secondary","download")
	U.button(actions,"New sale",app.go.bind("pos"),"primary","plus")
	var box = U.card(body)
	var bar = U.row(box)
	var search = search_field(bar,"Search receipt, date, employee, SKU or item")
	search.text = query
	search.text_changed.connect(func(t):
		query = t.strip_edges()
		index = 0
		draw_list())
	var employee = U.select(bar,people(true),"",170)
	employee.select(person)
	employee.item_selected.connect(func(i):
		person = i
		index = 0
		draw_list())
	var filter = U.select(bar,["All activity","Sales","Returns","Refunded sales"],"",158)
	filter.select(kind)
	filter.item_selected.connect(func(i):
		kind = i
		index = 0
		draw_list())
	listing = U.col(box,0)
	draw_list()

func draw_list():
	U.clear(listing)
	filtered = []
	var returned_ids = {}
	for refund in d.returns:
		returned_ids[refund.sale] = true
	for x in d.sales+d.returns:
		if kind==3 and not returned_ids.has(x.id):
			continue
		if (kind==1 and x.has("sale")) or (kind==2 and not x.has("sale")):
			continue
		if person and x.employee!=staff_id(person,true):
			continue
		var keywords = "#%s #%s %s %s" % [x.id,x.get("sale",x.id),x.date,x.staff]
		for line in x.items:
			keywords += " "+line.name+" "+line.sku
		if query and keywords.findn(query)<0:
			continue
		filtered.append(x)
	filtered.sort_custom(func(a,b): return a.id>b.id)
	if not filtered:
		U.empty(listing,"No matching transactions","Try another filter or complete a sale at the register.","receipt-text")
		return
	var widths = [0.86,1.15,1.15,1.65,1.12,1.1]
	U.table(listing,["Receipt","Date","Employee","Items","Activity","Total"],widths,38)
	for x in filtered.slice(index*25,index*25+25):
		var returned = x.has("sale")
		var names = []
		for item in x.items:
			names.append(item.name+" × "+V.qty(item.qty)+" "+item.unit)
		var status = func(box):
			if returned:
				U.badge(box,"Return",U.RED,U.ROSE)
			elif returned_ids.has(x.id):
				U.badge(box,"Partial" if db.remaining(x) else "Refunded",U.ORANGE,U.PEACH)
			else:
				U.badge(box,"Sale")
		var a = U.record(listing,["#"+str(x.id),x.date,x.staff,", ".join(names),status,cash(-x.total if returned else x.total)],widths,38,54)
		U.button(a,"",details.bind(x.get("sale",x.id)),"ghost","chevron-right","View sale and returns")
		U.line(listing)
	pager(listing,filtered.size(),index,25,func(n):
		index = n
		draw_list()
		app.scroll.scroll_vertical = 0)

func export_sales():
	export_file("sales",Files.sales(filtered))

func details(id):
	var sale = V.find(d.sales,id)
	var area = app.dialog("Sale details",590,450)
	receipt_header(area,sale)
	receipt_lines(area,sale)
	var left = db.remaining(sale)
	for r in d.returns:
		if r.sale!=id:
			continue
		U.line(area)
		U.label(area,"Return #%d   ·   %s   ·   %s" % [r.id,r.date,V.money(-r.total,sale.currency)],15,U.RED,620)
		for line in r.items:
			U.paragraph(area,line.name+"  ×  "+V.qty(line.qty)+" "+line.unit+"   ·   "+V.money(line.total,sale.currency),13)
		if r.notes:
			U.paragraph(area,r.notes,13)
	if not left:
		U.badge(area,"Fully refunded",U.RED,U.ROSE)
	U.button(app.dialog_actions,"Save receipt",save_receipt.bind(sale),"secondary","download")
	if left:
		app.footer("Return items",return_items.bind(sale),"primary","rotate-ccw","")
	else:
		app.footer("Done",app.close_dialog,"primary","","")

func return_items(sale):
	var left = db.remaining(sale)
	var area = app.dialog("Return items  ·  #"+str(sale.id),550,365)
	U.paragraph(area,"Enter the quantities to refund. Use zero to skip an item. Full remaining quantities are selected by default.")
	var inputs = {}
	for id in left:
		var l = left[id]
		var h = U.row(area)
		var box = U.fill(U.col(h,4))
		U.cell(box,l.name,1,U.INK,580)
		U.cell(box,V.qty(l.qty)+" "+l.unit+" returnable",1,U.MUTED,460,13)
		inputs[id] = U.edit(h,V.qty(l.qty),"0",110)
		U.label(h,l.unit if l.unit.length()<12 else l.unit.left(10)+"…").tooltip_text = l.unit
	var notes = U.field(area,"Reason (optional)","","Reason for return",500)
	app.footer("Review return",func():
		var amounts = {}
		var refund_total = 0
		for id in inputs:
			var l = left[id]
			var q = V.parse(inputs[id].text,3)
			if q<0 or q>l.qty or (not l.fractional and q%1000):
				app.error("Check the return quantity for "+l.name+".")
				return
			if q>0:
				amounts[id] = q
				refund_total += V.portion(l.subtotal-l.discount,q,l.qty)+V.portion(l.tax,q,l.qty)
		if not amounts:
			app.error("Enter a quantity to return.")
			return
		var reason = notes.text
		var prompt = "Record a refund of "+V.money(refund_total,sale.currency)+" and put the selected quantities back in inventory? Issue payment separately."
		app.confirm("Confirm return",prompt,func():
			if app.finish(db.refund(sale.id,amounts,reason),"Return saved and inventory restored."):
				details(sale.id),"Confirm refund",true))
