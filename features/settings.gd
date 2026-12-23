extends "res://ui/page.gd"
const Storage = preload("res://core/storage.gd")

func render():
	var actions = heading("Settings","Business details, checkout rules and local files")
	U.button(actions,"Open data folder",app.open_folder.bind(""),"secondary","folder-open")
	var s = d.settings
	var box = U.card(body,20,15)
	section(box,"Business preferences")
	var grid = U.grid(box,3)
	var business = U.field(grid,"Business name",s.name,"Shop name",65)
	var currency = U.field(grid,"Currency code",s.currency,"USD",3)
	var tax = U.field(grid,"Sales tax (%)",V.decimal(s.tax,2,true),"0 for no tax")
	var negative = U.check(box,"Allow sales and adjustments below zero stock",s.negative)
	U.line(box)
	var units = U.field(box,"Product units · separate with commas",", ".join(s.units),"each, g, kg, oz, lb, L",1500)
	var categories_box = U.field(box,"Expense categories · separate with commas",", ".join(s.categories),"Rent, Utilities, Payroll",1500)
	U.paragraph(box,"Amounts use two decimals. Tax applies after discounts. Keep units and categories that are already in use. Changing currency relabels values without converting them.",13)
	var save = U.row(box)
	U.space(save)
	U.button(save,"Save settings",func():
		var changes = {"name":business.text.strip_edges(),"currency":currency.text.strip_edges().to_upper(),"tax":V.parse(tax.text),
			"negative":negative.button_pressed,"units":split_list(units.text),"categories":split_list(categories_box.text)}
		if changes.currency!=s.currency and (d.products or d.expenses or d.budgets):
			app.confirm("Change currency?","Existing amounts will be displayed in "+changes.currency+" without exchange-rate conversion. Original receipts retain their currency.",apply.bind(changes),"Change currency",true)
		else:
			apply(changes),"primary","save")
	var files = U.card(body,20,13)
	section(files,"Backups & local data")
	U.paragraph(files,"Your "+("sample shop" if app.real_db else "business")+" is stored in "+db.disk.path+". Backups are separate JSON files. Copy them to another device for protection against disk loss.")
	var bar = U.row(files)
	U.button(bar,"Make backup",backup,"primary","database")
	U.button(bar,"Restore backup",browse,"secondary","upload")
	U.button(bar,"Backups",app.open_folder.bind("backups"),"secondary","folder-open")
	U.button(bar,"Exports",app.open_folder.bind("exports"),"secondary","folder-open")
	U.button(bar,"Receipts",app.open_folder.bind("receipts"),"secondary","folder-open")
	var demo = U.card(body,20,10)
	var title = section(demo,"Sample shop")
	U.button(title,"Exit sample shop" if app.real_db else "Open sample shop",app.toggle_sample,"secondary","store")
	U.paragraph(demo,"Explore an independent shop with products, receipts and budgets. Changes to the sample shop stay in sample.json. Tallydesk starts in your own shop each time.")

func split_list(source):
	var values = []
	for x in source.split(","):
		values.append(x.strip_edges())
	return values

func apply(changes):
	app.finish(db.save_settings(changes),"Settings saved.")

func backup():
	var path = Files.destination("backups","sample" if app.real_db else "business",".json")
	var err = db.disk.backup(d,path)
	if err:
		app.error(err)
		return
	app.notify("Saved backups/"+path.get_file())

func browse():
	var dialog = FileDialog.new()
	dialog.title = "Select a Tallydesk backup"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.json ; Tallydesk JSON backups"])
	var folder = ProjectSettings.globalize_path("user://backups")
	DirAccess.make_dir_recursive_absolute(folder)
	app.add_child(dialog)
	dialog.current_dir = folder
	dialog.file_selected.connect(prepare_restore)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered_clamped(Vector2i(780,520),0.9)

func prepare_restore(path):
	var raw = Storage.read(path)
	var copy = Storage.decode(raw)
	if not copy:
		app.error("This file is not a valid Tallydesk v1 backup. Nothing was changed.")
		return
	var detail = "Replace this shop with "+copy.settings.name+" (%d products, %d sales)? The cart will clear. A safety backup is made first when current records are readable." % [copy.products.size(),copy.sales.size()]
	app.confirm("Restore backup?",detail,func():
		if Storage.read(path)!=raw:
			app.error("The selected file changed. Select it again.")
			return
		if not db.disk.locked:
			var err = db.disk.backup(d,Files.destination("backups","before-restore",".json"))
			if err:
				app.error("Could not back up the current ledger. Restore stopped.")
				return
		var result = db.restore(path)
		if result:
			app.error(result)
			return
		app.cart.clear()
		app.order_token = ""
		app.cashier = 0
		app.discount = "0"
		app.go("dashboard")
		app.notify("Backup restored."),"Restore",true)
