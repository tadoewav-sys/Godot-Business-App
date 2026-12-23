extends SceneTree
## Runs the real scenes and signals against a unique disposable ledger.
const Book = preload("res://core/ledger.gd")
const V = preload("res://core/values.gd")
const M = preload("res://core/metrics.gd")
const Files = preload("res://core/files.gd")
const Main = preload("res://scenes/main.tscn")
var app
var checks = 0
var failures = 0
var folder = "user://qa-"+str(Time.get_ticks_usec())
var path = folder+"/book.json"

func check(value,label):
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _initialize():
	run.call_deferred()

func start():
	app = Main.instantiate()
	app.db = Book.new(path)
	root.add_child(app)

func controls(node,type):
	return node.find_children("*",type,true,false).filter(func(n): return n.get_window()==root)

func button(node,title):
	for b in controls(node,"Button"):
		if b.text==title or b.tooltip_text==title:
			return b
	push_error("Missing button "+title)
	failures += 1
	return Button.new()

func click(title):
	var b = button(app.modal if app.modal else app.body,title)
	check(not b.disabled,"Enabled "+title)
	b.pressed.emit()

func navigate(key):
	app.nav_buttons[key].pressed.emit()
	check(app.current==key,key)

func input(e,text):
	e.text = text
	e.text_changed.emit(text)

func choose(e,i):
	e.select(i)
	e.item_selected.emit(i)

func run():
	Files.base_dir = folder+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	start()
	await process_frame
	check(app.current=="dashboard" and app.db.data.sales.is_empty(),"clean dashboard")
	navigate("settings")
	var edits = controls(app.body,"LineEdit")
	input(edits[0],"The Test Store")
	input(edits[2],"7.5")
	input(edits[3],edits[3].text+", meter")
	input(edits[4],edits[4].text+", Repairs")
	click("Save settings")
	check(app.db.data.settings.units.back()=="meter" and app.db.data.settings.tax==750,"saved settings")
	navigate("team")
	click("Add employee")
	edits = controls(app.modal,"LineEdit")
	input(edits[0],"Ada")
	input(edits[1],"Cashier")
	click("Save employee")
	click("Configure sharing")
	var choices = controls(app.modal,"OptionButton")
	check(choices[2].selected==1,"auto selected second staff")
	controls(app.modal,"CheckBox")[0].button_pressed = true
	click("Split evenly (50/50)")
	click("Save rules")
	check(app.db.data.settings.sharing,"sharing on")
	navigate("dashboard")
	click("Add product")
	click("Add product")
	check(app.dialog_error.visible,"required fields")
	edits = controls(app.modal,"LineEdit")
	var values = ['Peaches, "Gold"',"00127","Fruit","12","4","3.5","2","=example"]
	for i in values.size():
		input(edits[i],values[i])
	choose(controls(app.modal,"OptionButton")[0],2)
	click("Add product")
	check(app.db.data.products.size()==1,"new product")
	var id = app.db.data.products[0].id
	click("Receive or adjust stock")
	edits = controls(app.modal,"LineEdit")
	input(edits[1],"0.5")
	click("Save movement")
	check(app.db.data.products[0].qty==4000,"purchase")
	click("View stock history")
	click("Done")
	click("Export CSV")
	navigate("pos")
	app.page.search.text_submitted.emit("00127")
	var q = controls(app.page.cart_area,"LineEdit")[0]
	input(q,"4.1")
	check(app.page.checkout_button.disabled,"prevent oversell")
	input(q,"1.25")
	choose(controls(app.body,"OptionButton")[1],1)
	input(controls(app.body,"LineEdit").back(),"10")
	click("Review sale")
	var confirm = app.modal_submit
	confirm.pressed.emit()
	confirm.pressed.emit()
	check(app.db.data.sales.size()==1 and app.db.data.products[0].qty==2750,"double signal")
	var sale = app.db.data.sales[0]
	check(sale.staff=="Ada" and sale.total==1451,"receipt")
	click("Save receipt")
	click("New sale")
	navigate("expenses")
	click("Set budget")
	edits = controls(app.modal,"LineEdit")
	input(edits[1],"10")
	click("Save budget")
	click("Add expense")
	edits = controls(app.modal,"LineEdit")
	input(edits[0],"1.00")
	input(edits[2],"Lease")
	click("Save expense")
	check(M.budgets(app.db.data,V.today().left(7)).Rent.actual==100,"budget linked")
	click("Export CSV")
	navigate("reports")
	click("Apply filters")
	check(app.page.report.net==750 and M.shares(app.db.data,app.page.report).values()==[375,375],"business results")
	click("Export CSV")
	for title in ["Summary report","Sales and returns","Expenses","Inventory balances"]:
		click(title)
	click("Done")
	navigate("settings")
	click("Make backup")
	var files = DirAccess.get_files_at(folder+"/backups")
	check(files.size()==1,"made backup")
	var backup = folder+"/backups/"+files[0]
	app.queue_free()
	await process_frame
	start()
	check(app.db.data.sales.size()==1 and app.db.data.products[0].qty==2750,"new scene loads saved data")
	navigate("sales")
	click("View sale and returns")
	click("Return items")
	input(controls(app.modal,"LineEdit")[0],"0.25")
	click("Review return")
	click("Confirm refund")
	check(app.db.data.products[0].qty==3000,"partial return")
	click("Return items")
	click("Review return")
	click("Confirm refund")
	check(app.db.data.products[0].qty==4000,"full return")
	click("Done")
	navigate("reports")
	check(app.page.report.net==-100 and app.page.report.refunds==2,"returns reported")
	navigate("settings")
	app.page.prepare_restore(backup)
	click("Restore")
	check(app.db.data.returns.is_empty() and app.db.data.products[0].qty==2750,"restored backup")
	navigate("inventory")
	click("Archive product")
	click("Archive")
	check(app.db.data.products[0].archived,"archive")
	choose(controls(app.body,"OptionButton")[0],3)
	click("Reactivate")
	click("Reactivate")
	check(not app.db.data.products[0].archived,"reactivate")
	check(DirAccess.get_files_at(folder+"/receipts").size()==1,"receipt saved")
	var exports = DirAccess.get_files_at(folder+"/exports")
	check(exports.size()==6,"six exports")
	for file in exports:
		var file_path = folder+"/exports/"+file
		var handle = FileAccess.open(file_path,FileAccess.READ)
		var header = handle.get_csv_line()
		var row = handle.get_csv_line()
		check(header.size()==row.size() and header.size()>2,"CSV shape "+file)
		if file.begins_with("inventory-") and not file.begins_with("inventory-balances"):
			check(row[1]==values[0] and row[7]=="4" and row[11]=="'=example","CSV escaping")
	print("UI: %d checks, %d failures" % [checks,failures])
	print("Test workspace: ",ProjectSettings.globalize_path(folder))
	app.queue_free()
	await process_frame
	if not "--keep" in OS.get_cmdline_user_args():
		for sub in ["exports","receipts","backups",""]:
			var dir = ProjectSettings.globalize_path(folder.path_join(sub))
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)
	quit(int(failures>0))
