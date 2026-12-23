extends "res://ui/page.gd"
var month = V.today().left(7)
var category = ""
var index = 0
var entries
var selected = []

func render():
	var actions = heading("Budget & expenses","Monthly limits and operating costs")
	U.button(actions,"Set budget",set_budget.bind(""),"secondary","wallet")
	U.button(actions,"Add expense",add_expense,"primary","plus")
	var bar = U.row(body,8)
	U.button(bar,"",step.bind(-1),"secondary","chevron-left","Previous month")
	U.label(bar,V.month_name(month),18,U.INK,660).custom_minimum_size.x = 168
	U.button(bar,"",step.bind(1),"secondary","chevron-right","Next month")
	U.button(bar,"This month",func():
		month = V.today().left(7)
		index = 0
		app.refresh(),"link")
	U.space(bar)
	U.button(bar,"Edit categories",app.go.bind("settings"),"link","settings")
	var budgets = M.budgets(d,month)
	var limit = 0
	var spent = 0
	var missing = 0
	for b in budgets.values():
		limit += b.limit
		spent += b.actual
		if not b.set:
			missing += b.actual
	var metrics = U.row(body,14)
	summary_card(metrics,"Total budget",cash(limit),"Across all categories","wallet",U.BLUE,U.PALE)
	summary_card(metrics,"Actual expenses",cash(spent),cash(missing)+" without a limit","receipt-text",U.ORANGE,U.PEACH)
	summary_card(metrics,"Remaining",cash(limit-spent),"Budget less all expenses","coins",U.GREEN,U.MINT)
	var box = U.card(body,18,9)
	section(box,"Category budgets")
	var table = U.col(box,0)
	var widths = [1.3,1,1,1,1.5]
	U.table(table,["Category","Budget","Actual","Remaining","Usage"],widths,38)
	for key in budgets:
		var b = budgets[key]
		var left = b.limit-b.actual
		var use = b.actual/float(b.limit) if b.limit else (1.0 if b.actual else 0.0)
		var bar_cell = func(cell):
			if not b.set:
				U.cell(cell,"No limit set",1,U.MUTED,460,12)
				return
			var fg = U.RED if left<0 else (U.ORANGE if use>=0.8 else U.GREEN)
			var note = "Over budget" if left<0 else ("Limit reached" if use>=1 else ("Near limit" if use>=0.8 else str(roundi(use*100))+"% used"))
			U.cell(cell,note,1,fg,570,12)
			U.progress(cell,use,fg)
		var row = U.record(table,[key,cash(b.limit) if b.set else "—",cash(b.actual),cash(left) if b.set else "—",bar_cell],widths,38,53)
		U.button(row,"",set_budget.bind(key),"ghost","pencil","Edit budget")
		U.line(table)
	var list_box = U.card(body,18,10)
	var head = section(list_box,"Expenses")
	var filter = U.select(head,["All categories"]+d.settings.categories,category,175)
	filter.item_selected.connect(func(i):
		category = filter.text if i else ""
		index = 0
		draw_list())
	U.button(head,"Export CSV",export_expenses,"secondary","download")
	entries = U.col(list_box,0)
	draw_list()

func step(delta):
	var anchor = month+"-01"
	if (delta<0 and month=="1900-01") or (delta>0 and month=="9999-12"):
		return
	month = V.shift(anchor,-1 if delta<0 else 32).left(7)
	index = 0
	app.refresh()

func set_budget(key):
	var area = app.dialog("Set monthly budget",470,250)
	var category_box = U.choice(area,"Expense category",d.settings.categories,key)
	var date = U.field(area,"Month (YYYY-MM)",month)
	var value = U.field(area,"Budget ("+d.settings.currency+")","","0.00")
	var fill_budget = func():
		var budget = M.budgets(d,date.text)[category_box.text]
		value.text = V.decimal(budget.limit) if budget.set else ""
	fill_budget.call()
	category_box.item_selected.connect(func(_i): fill_budget.call())
	date.text_changed.connect(func(_t): fill_budget.call())
	app.footer("Save budget",func():
		var err = db.budget(date.text,category_box.text,V.parse(value.text))
		if not err:
			month = date.text
			index = 0
		app.finish(err,"Budget saved."))

func add_expense():
	expense_form({})

func expense_form(source):
	var area = app.dialog("Repeat expense" if source else "Add expense",560,305)
	var grid = U.grid(area)
	var amount = U.field(grid,"Amount ("+d.settings.currency+")",V.decimal(source.amount) if source else "","0.00")
	var date = U.field(grid,"Date",V.today())
	var cat = U.choice(grid,"Category",d.settings.categories,source.get("category",category))
	var who = U.choice(grid,"Employee (optional)",people(true,"Unassigned"),db.employee_name(source.get("employee",0)))
	var description = U.field(area,"Description",source.get("description",""),"What was this expense for?",500)
	U.paragraph(area,"Enter stock purchases in Inventory. Each saved expense reduces the budget for its date and category.",13)
	app.footer("Save expense",func():
		var err = db.expense(date.text,cat.text,V.parse(amount.text),description.text,staff_id(who.selected,true))
		if not err:
			month = date.text.left(7)
			index = 0
			category = ""
		app.finish(err,"Expense recorded."))

func draw_list():
	U.clear(entries)
	selected = d.expenses.filter(func(x): return x.date.left(7)==month and (not category or category==x.category))
	selected.sort_custom(func(a,b): return a.date>b.date or (a.date==b.date and a.id>b.id))
	if not selected:
		U.empty(entries,"No expenses here","Choose another month or add an expense.","wallet")
		return
	var widths = [1,1.15,1.8,1.1,1]
	U.table(entries,["Date","Category","Description","Employee","Amount"],widths,90)
	for x in selected.slice(index*20,index*20+20):
		var row = U.record(entries,[x.date,x.category,x.description,db.employee_name(x.employee),cash(x.amount)],widths,90)
		U.button(row,"Repeat",expense_form.bind(x),"link","rotate-ccw","Create a new expense from this one")
		U.line(entries)
	pager(entries,selected.size(),index,20,func(n):
		index = n
		draw_list())

func export_expenses():
	export_file("expenses-"+month,Files.expenses(db,selected))
