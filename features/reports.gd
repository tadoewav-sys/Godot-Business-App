extends "res://ui/page.gd"
var start = V.today().left(7)+"-01"
var end = V.today()
var staff = 0
var product = 0
var category = ""
var report
var stock_index = 0
var stock_table
var limited = false

func render():
	var actions = heading("Reports","Inclusive date range  ·  "+d.settings.currency)
	U.button(actions,"Formulas",app.help_panel,"secondary","circle-help")
	U.button(actions,"Export CSV",export_menu,"primary","download")
	var box = U.card(body,16,10)
	var fields = U.row(box,10)
	var a = U.field(fields,"From",start,"YYYY-MM-DD")
	var b = U.field(fields,"Through",end,"YYYY-MM-DD")
	var employee = U.choice(fields,"Employee",people(true),"All employees" if not staff else db.employee_name(staff))
	var category_names = categories()
	for s in d.sales:
		for line in s.items:
			if not category_names.has(line.category):
				category_names.append(line.category)
	var cat = U.choice(fields,"Product category",["All categories"]+category_names,category)
	var options = ["All products"]
	var selected = 0
	for p in d.products:
		if p.id==product:
			selected = options.size()
		options.append(p.name+" · "+p.sku)
	var choice = U.choice(fields,"Product",options,options[selected])
	var bar = U.row(box,5)
	U.button(bar,"This month",period.bind(0),"link")
	U.button(bar,"Last 30 days",period.bind(30),"link")
	U.button(bar,"This year",period.bind(-1),"link")
	U.space(bar)
	U.button(bar,"Reset",app.go.bind("reports"),"ghost","rotate-ccw")
	U.button(bar,"Apply filters",func():
		if not V.date_ok(a.text) or not V.date_ok(b.text) or a.text>b.text:
			app.error("Use YYYY-MM-DD and a start date no later than the end date.")
			return
		start = a.text
		end = b.text
		staff = staff_id(employee.selected,true)
		category = cat.text if cat.selected else ""
		product = d.products[choice.selected-1].id if choice.selected else 0
		stock_index = 0
		app.refresh(),"primary","list-filter")
	report = M.summary(d,start,end,staff,product,category)
	limited = product!=0 or category!=""
	var info = "Applied  ·  "+start+" to "+end+"   /   "+employee.text+"   /   "+cat.text+"   /   "+choice.text
	if limited:
		info += "\nProduct filters apply to sales and inventory. Expenses cannot be allocated to products, so net profit is omitted."
	if staff:
		info += "\nOnly expenses assigned to this employee are included. Stock balances cover the business."
	U.paragraph(box,info,13)
	var pair = U.row(body,16)
	var income = U.card(pair,19,12)
	section(income,"Profit & loss")
	total(income,"Sales revenue",report.revenue)
	total(income,"Cost of goods sold",report.cogs)
	total(income,"Gross profit",report.gross,true)
	U.line(income)
	total(income,"Expenses",report.expenses)
	if not limited:
		total(income,"Est. net profit",report.net,true,U.RED if report.net<0 else U.GREEN)
	var activity = U.card(pair,19,12)
	section(activity,"Sales activity")
	total(activity,"Discounts after returns",report.discount)
	total(activity,"Tax after returns",report.tax)
	total(activity,"Refunds incl. tax",report.returned)
	U.line(activity)
	total(activity,"Total incl. tax",report.collected,true)
	U.paragraph(activity,"%d sales  ·  %d returns. Revenue excludes tax and includes the effect of returns." % [report.count,report.refunds],13)
	var team = U.card(body,18,10)
	section(team,"Employee sales")
	var table = U.col(team,0)
	var widths = [1.5,0.7,0.8,1.15,1.1,1.15,1.15]
	var shares = M.shares(d,report) if not limited and not staff else {}
	U.table(table,["Employee","Sales","Returns","Revenue","COGS","Gross profit","Est. share"],widths)
	for id in report.staff:
		var x = report.staff[id]
		U.record(table,[x.name,x.count,x.returns,cash(x.revenue),cash(x.cogs),cash(x.revenue-x.cogs),cash(shares[id]) if shares.has(id) else "—"],widths)
	if shares:
		U.paragraph(team,"Shares are calculated for the full selected range using "+V.decimal(d.settings.pool,2,true)+"% of positive "+d.settings.basis.to_lower()+".",13)
	var expense_box = U.card(body,18,9)
	section(expense_box,"Expenses by category")
	var totals = {}
	for x in report.spending:
		totals[x.category] = totals.get(x.category,0)+x.amount
	for key in totals:
		total(expense_box,key,totals[key])
	if not totals:
		U.paragraph(expense_box,"No expenses matched this period.")
	var stock = U.card(body,18,10)
	var top = section(stock,"Inventory at "+end)
	U.label(top,cash(report.value),17,U.INK,630)
	U.paragraph(stock,"Opening stock plus changes through the end date. Includes archived products. Units and product categories reflect the current catalog.",13)
	stock_table = U.col(stock,0)
	draw_stock()

func draw_stock():
	U.clear(stock_table)
	if report.stock.is_empty():
		U.empty(stock_table,"No stock in this range","Try another date or product filter.","package")
		return
	var widths = [1.6,1.05,1.05,1.05,1.1,1.1]
	U.table(stock_table,["Product","Opening","Change","Closing","Cost / unit","Value"],widths)
	for x in report.stock.slice(stock_index*25,stock_index*25+25):
		var unit = " "+x.p.unit
		U.record(stock_table,[x.p.name,V.qty(x.opening)+unit,V.qty(x.change)+unit,V.qty(x.closing)+unit,cash(x.cost),cash(x.value)],widths)
		U.line(stock_table)
	pager(stock_table,report.stock.size(),stock_index,25,func(n):
		stock_index = n
		draw_stock())

func period(days):
	end = V.today()
	start = V.shift(end,1-days) if days>0 else (end.left(4)+"-01-01" if days<0 else end.left(7)+"-01")
	stock_index = 0
	app.refresh()

func export_menu():
	var area = app.dialog("Export CSV",490,325)
	U.paragraph(area,"Applied filters for "+start+" through "+end+". Files are saved in the exports folder.")
	for label in ["Summary report","Sales and returns","Expenses","Inventory balances"]:
		U.button(area,label,export_selection.bind(label),"secondary","download")
	app.footer("Open exports folder",func(): app.open_folder("exports"),"primary","folder-open","Done")

func export_selection(label):
	match label:
		"Sales and returns":
			export_file("sales",Files.sales([],report.rows))
		"Expenses":
			export_file("expenses",Files.expenses(db,report.spending))
		"Inventory balances":
			export_file("inventory-balances",Files.balances(report.stock))
		_:
			var rows = [["From","Through","Currency","Employee filter","Product category","Product SKU","Section","Metric","Value"]]
			var base = [start,end,d.settings.currency,Files.safe(db.employee_name(staff)) if staff else "All",Files.safe(category) if category else "All",Files.safe(V.find(d.products,product).get("sku","All"))]
			for key in ["revenue","cogs","gross","expenses","net","discount","tax","collected","returned","value"]:
				if key=="net" and limited:
					continue
				var label_text = {"gross":"Gross profit","net":"Estimated net profit","collected":"Total including tax","returned":"Refunds including tax","value":"Inventory value"}.get(key,key.capitalize())
				rows.append(base+["Business",label_text,V.decimal(report[key])])
			for id in report.staff:
				var e = report.staff[id]
				for key in ["count","returns","revenue","cogs"]:
					rows.append(base+[Files.safe(e.name),"Sales" if key=="count" else key.capitalize(),e[key] if key in ["count","returns"] else V.decimal(e[key])])
			if not limited and not staff:
				var shares = M.shares(d,report)
				for id in shares:
					rows.append(base+[Files.safe(db.employee_name(id)),"Estimated share · "+d.settings.basis,V.decimal(shares[id])])
			export_file("report",rows)
