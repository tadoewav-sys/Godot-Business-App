extends "res://ui/page.gd"
const Chart = preload("res://ui/chart.gd")
const Ring = preload("res://ui/ring.gd")
var period = 7

func render():
	var day = V.today()
	var weekday = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"][Time.get_date_dict_from_system().weekday]
	var actions = heading("Dashboard",weekday+", "+V.MONTHS[day.substr(5,2).to_int()-1]+" "+str(day.right(2).to_int())+", "+day.left(4))
	U.button(actions,"Add expense",app.go.bind("expenses","add_expense"),"secondary","wallet")
	U.button(actions,"New sale",app.go.bind("pos"),"primary","plus")
	if not d.products and not d.sales and not app.db.disk.locked:
		welcome()
	var today = M.summary(d,day,day)
	var month = M.summary(d,day.left(7)+"-01",day)
	var cards = U.row(body,14)
	summary_card(cards,"Today’s sales",cash(today.revenue),str(today.count)+" sales  ·  "+str(today.refunds)+" returns","shopping-bag",U.BLUE,U.PALE)
	summary_card(cards,"Monthly sales",cash(month.revenue),str(month.count)+" sales  ·  excludes tax","trending-up",U.GREEN,U.MINT)
	summary_card(cards,"Expenses",cash(month.expenses),"This month","wallet",U.ORANGE,U.PEACH)
	summary_card(cards,"Est. net profit",cash(month.net),"COGS  "+cash(month.cogs),"chart-no-axes-combined",U.PURPLE,U.LILAC)
	var row = U.row(body,16)
	var chart_box = U.card(row,18,10)
	chart_box.get_parent().size_flags_stretch_ratio = 1.85
	var top = section(chart_box,"Sales & expenses")
	var filter = U.select(top,["Last 7 days","Last 14 days","Last 30 days"],"Last %d days"%period,137)
	filter.item_selected.connect(func(index):
		period = [7,14,30][index]
		app.refresh())
	var legend = U.row(chart_box,7)
	var chart = Chart.new()
	chart.configure(M.summary(d,V.shift(day,1-period),day),period,d.settings.currency)
	for pair in [["Revenue",chart.blue],["Expenses",chart.amber]]:
		U.panel(legend,pair[1],5,5,Color.TRANSPARENT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		U.label(legend,pair[0],12,U.MUTED)
		U.space(legend,6)
	chart_box.add_child(chart)
	var stock = U.card(row,18,15)
	var sh = section(stock,"Inventory status")
	U.button(sh,"",app.go.bind("inventory"),"link","arrow-up-right","View inventory")
	var group = U.row(stock,13)
	var ring = Ring.new()
	ring.custom_minimum_size = Vector2(106,132)
	group.add_child(ring)
	var alerts = []
	for p in d.products:
		if p.archived:
			continue
		if p.qty<=p.low:
			alerts.append(p)
		ring.counts[2 if p.qty<=0 else (1 if p.qty<=p.low else 0)] += 1
	var labels = U.fill(U.col(group,13))
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var entry = U.row(labels,7)
		U.panel(entry,ring.colors[i],4,4,Color.TRANSPARENT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		U.cell(entry,["In stock","Low stock","Out of stock"][i],1,U.MUTED,460,12)
		U.label(entry,ring.counts[i],13,U.INK,630)
	U.line(stock)
	U.label(stock,"Inventory value",13,U.MUTED,500)
	U.label(stock,cash(month.value),21,U.INK,680,true)
	var lower = U.row(body,16)
	var recent = U.card(lower,18,8)
	recent.get_parent().size_flags_stretch_ratio = 1.85
	var rh = section(recent,"Recent transactions")
	U.button(rh,"View all",app.go.bind("sales"),"link","arrow-right")
	var transactions = d.sales+d.returns
	transactions.sort_custom(func(a,b): return a.id>b.id)
	if not transactions:
		U.empty(recent,"No transactions yet","Completed sales and returns will appear here.","receipt-text")
	else:
		var widths = [1.1,1.2,1,1.1]
		U.table(recent,["Receipt","Employee","Date","Total"],widths,32)
		for x in transactions.slice(0,5):
			var is_return = x.has("sale")
			var a = U.record(recent,[("Return " if is_return else "Sale ")+"#"+str(x.id),x.staff,V.short_date(x.date),cash(-x.total if is_return else x.total)],widths,32,34)
			U.button(a,"",open_sale.bind(x.get("sale",x.id)),"ghost","chevron-right","View receipt")
	var low = U.card(lower,18,11)
	var head = section(low,"Low stock")
	if alerts.size():
		U.badge(head,str(alerts.size()),U.ORANGE,U.PEACH)
		alerts.sort_custom(func(a,b): return a.qty<b.qty)
		for p in alerts.slice(0,4):
			var h = U.row(low,8)
			U.tile(h,"package",U.ORANGE,U.PEACH,32)
			var left = U.fill(U.col(h,2))
			U.cell(left,p.name,1,U.INK,580,13)
			U.cell(left,V.qty(p.qty)+" "+p.unit+" left",1,U.RED if p.qty<=0 else U.ORANGE,520,12)
			U.button(h,"",restock.bind(p.id),"ghost","plus","Receive stock")
		U.button(low,"Review inventory",app.go.bind("inventory","show_low"),"link","arrow-right")
	else:
		U.empty(low,"No low-stock alerts","Set a threshold on each product to see alerts.","circle-check")
	var limits = M.budgets(d,day.left(7))
	for key in limits:
		var budget = limits[key]
		if budget.set and budget.actual>0 and budget.actual*10>=budget.limit*8:
			U.paragraph(U.panel(body,U.PEACH,12,9),key+" spending is "+cash(budget.actual)+" of "+cash(budget.limit)+" budgeted this month.",14,U.ORANGE)

func open_sale(id):
	app.go("sales")
	app.page.details(id)

func restock(id):
	app.go("inventory")
	app.page.adjust(id)

func welcome():
	var h = U.row(U.panel(body,Color("e9efff"),23,14,Color("d9e3ff"),14),10)
	var left = U.fill(U.col(h,7))
	U.label(left,"Welcome to Tallydesk",20,U.INK,680)
	U.label(left,"Add your first product or explore a separate sample shop.",14,U.MUTED,460,true)
	U.space(left,0,1)
	var actions = U.row(left,10)
	U.button(actions,"Add product",app.go.bind("inventory","add_product"),"primary","plus")
	U.button(actions,"Open sample shop",app.toggle_sample,"secondary","store")
	var art = TextureRect.new()
	art.texture = preload("res://assets/welcome.svg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(216,112)
	h.add_child(art)
