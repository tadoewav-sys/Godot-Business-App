extends SceneTree
const Ledger = preload("res://core/ledger.gd")
const V = preload("res://core/values.gd")
const M = preload("res://core/metrics.gd")
var path = "user://test-%d.json" % Time.get_ticks_usec()
var checks = 0
var failures = 0

func check(value,label):
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _initialize():
	run()
	print("Ledger: %d checks, %d failures" % [checks, failures])
	for suffix in ["",".previous",".backup",".new",".sample",".sample.previous",".broken",".tiny",".tiny.previous"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	quit(int(failures>0))

func run():
	var book = Ledger.new(path)
	var day = V.today()
	var month = day.left(7)
	check(V.date_ok("2024-02-29") and not V.date_ok("2025-02-29"),"leap date")
	for bad in ["-2","+2","1.000","1e4","nan","","3.2x","."]:
		check(V.parse(bad)==V.INVALID,"bad decimal "+bad)
	check(book.data.products.is_empty(),"no sample")
	check(book.employee(0,"Anna","Clerk")=="","employee")
	check(book.save_settings({"tax":750,"sharing":true,"second":2})=="","tax & sharing")
	var p = {"name":"Almonds","sku":"00054","category":"Food","unit":"kg","fractional":true,"price":1200,"cost":400,"qty":3500,"low":500,"notes":"local"}
	check(book.product(0,p)=="","add product")
	var id = book.data.products[0].id
	check(book.product(0,p)!="","duplicate SKU")
	check(book.adjust(id,"Purchase",500,400,day,"lot")=="","receive stock")
	check(book.checkout({id:4500},2,0,"a")!="","oversell")
	var stale = Ledger.new(path)
	check(book.checkout({id:1250},2,1000,"a")=="","checkout")
	check(stale.expense(day,"Rent",2,"conflict")!="","stale writer")
	check(book.checkout({id:1250},2,1000,"a")!="","double checkout")
	book = Ledger.new(path)
	check(book.data.sales.size()==1 and book.data.products[0].qty==2750,"reload exactly once")
	var sale = book.data.sales[0]
	check(sale.total==1451 and sale.tax==101 and sale.discount==150,"tax after discount")
	check(book.budget(month,"Rent",200)=="","budget")
	check(book.expense(day,"Rent",100,"Lease",2)=="","expense")
	check(M.budgets(book.data,month).Rent.actual==100,"category")
	var r = M.summary(book.data,day,day)
	check(r.staff[2].revenue==1350 and r.gross==850 and r.net==750,"attribution")
	check(M.shares(book.data,r)=={1:375,2:375},"net sharing")
	check(book.save_settings({"basis":"Gross profit","split":6000})=="","gross rule")
	check(M.shares(book.data,r)=={1:510,2:340},"gross split")
	check(book.disk.backup(book.data,path+".backup")=="","backup")
	check(book.refund(sale.id,{id:375},"partial")=="","partial")
	check(book.refund(sale.id,{id:1000},"too much")!="","over-return")
	check(book.refund(sale.id,{id:875},"balance")=="","remaining")
	book = Ledger.new(path)
	r = M.summary(book.data,day,day)
	check(r.revenue==0 and r.tax==0 and r.cogs==0 and r.refunds==2 and r.returned==1451,"complete reversal")
	check(book.data.products[0].qty==4000 and r.value==1600 and r.net==-100,"stock restored")
	check(book.restore(path+".backup")=="" and book.data.returns.is_empty(),"restore")
	check(book.restore(path+".missing")!="","invalid restore")
	check(book.save_settings({"negative":true})=="" and book.checkout({id:3000},1,0,"b")=="","allow negative")
	book.disk.write_verified(path,"broken")
	book = Ledger.new(path)
	check(book.disk.recovered and book.data.products[0].qty==2750,"recover previous file")
	var sample_path = path+".sample"
	var sample = Ledger.new(sample_path)
	check(preload("res://core/sample.gd").populate(sample)=="","sample shop")
	check(Ledger.new(sample_path).data.sales.size()>100,"sample persists")
	var date = V.shift(day,-12)
	var one_day = M.summary(sample.data,date,date)
	check(one_day.count>0 and one_day.count<sample.data.sales.size(),"inclusive dates")
	var pick = one_day.rows.front()
	var narrow = M.summary(sample.data,date,date,pick.event.employee,pick.line.product,pick.line.category)
	check(narrow.rows.size()>0 and narrow.rows.all(func(x): return x.line.product==pick.line.product and x.event.employee==pick.event.employee),"combined filters")
	check(one_day.stock.all(func(x): return x.opening+x.change==x.closing),"movement balance")
	var bad = sample.data.duplicate(true)
	bad.moves[0].qty += 1
	check(not sample.disk.valid(bad),"detect inventory mismatch")
	bad = sample.data.duplicate(true)
	bad.moves[-1].ref += 1
	check(not sample.disk.valid(bad),"detect misplaced stock reference")
	bad = sample.data.duplicate(true)
	bad.sales[0].items[0].discount += 1
	check(not sample.disk.valid(bad),"detect mismatched discount")
	bad = sample.data.duplicate(true)
	bad.version = 2
	check(not sample.disk.valid(bad),"reject future schema")
	var mug = sample.data.products[2]
	check(sample.checkout({mug.id:500},1,0,"half")!="","reject fractional whole product")
	check(sample.adjust(mug.id,"Adjustment",-1000,mug.cost,day,"Damage")=="","negative adjustment")
	check(sample.data.products[2].qty==mug.qty-1000,"adjustment applied")
	check(sample.budget("2025-13","Rent",5)!="" and sample.expense("2025-02-30","Rent",100,"X")!="","invalid dates")
	check(sample.save_settings({"tax":10001})!="","tax validation")
	check(sample.save_settings({"sharing":true,"first":1,"second":1})!="","split validation")
	check(sample.employee(0," ","")!="","missing employee name")
	check(sample.save_settings({"units":["each"]})!="","used units protected")
	check(sample.save_settings({"categories":["Other"]})!="","used categories protected")
	var before = sample.data.sales.size()
	sample.disk.path = ProjectSettings.globalize_path(path+".nonexistent/fail.json")
	sample.disk.original = ""
	check(sample.checkout({mug.id:1000},1,0,"write-fail")!="" and sample.data.sales.size()==before and sample.data.products[2].qty==mug.qty-1000,"write failure rolls back")
	var temp = Ledger.new(path+".broken")
	temp.disk.write_verified(temp.disk.path,"invalid")
	temp = Ledger.new(path+".broken")
	check(temp.disk.locked and temp.employee(0,"New","Role")!="" and temp.disk.read(temp.disk.path)=="invalid","lock damaged data")
	var portion = V.portion(100000000000000,999999999,1000000000)
	check(portion==99999999900000,"safe large pro rata")
	var cheap = Ledger.new(path+".tiny")
	var item = p.duplicate()
	item.price = 7
	item.cost = 3
	check(cheap.product(0,item)=="" and cheap.save_settings({"tax":1350})=="","small amounts")
	id = cheap.data.products[0].id
	check(cheap.checkout({id:3000},1,1550,"small")=="","discounted cents")
	var order = cheap.data.sales[0]
	for q in [1,120,357,1500,1022]:
		check(cheap.refund(order.id,{id:q},"rounding")=="","successive partial return")
	r = M.summary(cheap.data,day,day)
	check(r.tax==0 and r.cogs==0 and r.gross==0 and r.returned==order.total,"no residual cents")
	bad = cheap.data.duplicate(true)
	bad.returns[0].items[0].cost += 1
	check(not cheap.disk.valid(bad),"reject altered returns")
