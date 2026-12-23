extends "res://ui/page.gd"
var month = V.today().left(7)

func render():
	var actions = heading("Employees","Team sales and optional profit sharing")
	U.button(actions,"Add employee",edit.bind({}),"primary","plus")
	var first = month+"-01"
	var end = V.shift(V.shift(first,32).left(7)+"-01",-1)
	var r = M.summary(d,first,end)
	var shares = M.shares(d,r)
	var box = U.card(body,20,14)
	var head = section(box,"Sales by employee")
	U.button(head,"",change.bind(-1),"ghost","chevron-left","Previous month")
	U.label(head,V.month_name(month),14,U.INK,580)
	U.button(head,"",change.bind(1),"ghost","chevron-right","Next month")
	var table = U.col(box,0)
	var widths = [1.4,1.15,0.75,0.9,1.1,1.1,1.15]
	U.table(table,["Name","Role","Sales","Returns","Revenue","Gross profit","Est. share"],widths,38)
	for e in d.employees:
		var item = r.staff[e.id]
		var row = U.record(table,[e.name,e.role,str(item.count),str(item.returns),cash(item.revenue),cash(item.revenue-item.cogs),cash(shares[e.id]) if shares.has(e.id) else "—"],widths,38,56)
		U.button(row,"",edit.bind(e),"ghost","pencil","Edit employee")
		U.line(table)
	var s = d.settings
	var group = U.row(body,16)
	var rules = U.card(group,20,13)
	var title = section(rules,"Profit sharing")
	U.badge(title,"Enabled" if s.sharing else "Off",U.GREEN if s.sharing else U.MUTED,U.MINT if s.sharing else U.CANVAS)
	if s.sharing:
		U.paragraph(rules,V.decimal(s.pool,2,true)+"% of positive "+s.basis.to_lower()+" for the selected month.",14,U.INK)
		for id in shares:
			var rate = s.split if id==s.first else 10000-s.split
			total(rules,db.employee_name(id)+" ("+V.decimal(rate,2,true)+"%)",shares[id],false,U.BLUE)
	else:
		U.paragraph(rules,"Choose two employees and divide a percentage of positive net or gross profit. The default split is 50/50.")
	U.paragraph(rules,"Shares are estimates. They do not transfer cash, reduce revenue or create expenses.",13)
	U.button(rules,"Configure sharing",configure,"secondary","sliders-horizontal")
	var numbers = U.card(group,20,12)
	section(numbers,"Business results")
	total(numbers,"Revenue",r.revenue)
	total(numbers,"Cost of goods sold",r.cogs)
	total(numbers,"Gross profit",r.gross)
	total(numbers,"Operating expenses",r.expenses)
	U.line(numbers)
	total(numbers,"Est. net profit",r.net,true)

func change(delta):
	month = V.shift(month+"-01",-1 if delta<0 else 32).left(7)
	app.refresh()

func edit(employee):
	var area = app.dialog("Edit employee" if employee else "Add employee",450,170)
	var person = U.field(area,"Name",employee.get("name",""),"Full name",60)
	var role = U.field(area,"Role",employee.get("role",""),"e.g. Sales associate",60)
	app.footer("Save employee",func(): app.finish(db.employee(employee.get("id",0),person.text,role.text),"Employee saved."))

func configure():
	var s = d.settings
	var area = app.dialog("Profit sharing",540,455)
	var enabled = U.check(area,"Enable profit sharing",s.sharing)
	if d.employees.size()<2:
		U.paragraph(area,"Add a second employee before enabling sharing.",14,U.ORANGE)
	var grid = U.grid(area)
	var basis = U.choice(grid,"Calculation basis",["Net profit","Gross profit"],s.basis)
	var pool = U.field(grid,"Profit allocated (%)",V.decimal(s.pool,2,true))
	var a = U.choice(grid,"First employee",people(),db.employee_name(s.first))
	var b = U.choice(grid,"Second employee",people(),db.employee_name(s.second))
	if not s.second and d.employees.size()>1:
		b.select(1)
	var split = U.field(grid,"First employee’s split (%)",V.decimal(s.split,2,true))
	var rest = U.field(grid,"Second employee’s split (%)",V.decimal(10000-s.split,2,true))
	rest.editable = false
	var recalc = func(t):
		var percent = V.parse(t)
		rest.text = V.decimal(10000-percent,2,true) if percent>=0 and percent<=10000 else "—"
	split.text_changed.connect(recalc)
	U.button(area,"Split evenly (50/50)",func():
		split.text = "50"
		recalc.call("50"),"tab","scale")
	U.paragraph(area,"Gross profit = revenue − COGS. Net profit also deducts expenses. The selected percentage applies only to positive profit. Rounding differences go to the second employee.",13)
	app.footer("Save rules",func():
		app.finish(db.save_settings({"sharing":enabled.button_pressed,"basis":basis.text,"pool":V.parse(pool.text),"split":V.parse(split.text),"first":staff_id(a.selected),"second":staff_id(b.selected)}),"Sharing rules saved."))
