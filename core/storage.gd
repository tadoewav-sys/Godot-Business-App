extends RefCounted
## A committed file and its previous generation are kept in the same directory.
const V = preload("res://core/values.gd")
var path: String
var original = ""
var warning = ""
var locked = false
var recovered = false

func _init(file: String):
	path = ProjectSettings.globalize_path(file)

static func read(file: String) -> String:
	var f = FileAccess.open(file, FileAccess.READ)
	return f.get_as_text() if f else ""

static func integers(value):
	match typeof(value):
		TYPE_FLOAT:
			if is_finite(value) and abs(value) <= 9007199254740991 and value == floor(value):
				return int(value)
		TYPE_ARRAY:
			for i in value.size():
				value[i] = integers(value[i])
		TYPE_DICTIONARY:
			for key in value:
				value[key] = integers(value[key])
	return value

static func decode(raw: String) -> Dictionary:
	var parser = JSON.new()
	if raw.is_empty() or parser.parse(raw) != OK or not parser.data is Dictionary:
		return {}
	var data = integers(parser.data)
	return data if valid(data) else {}

static func fields(d, strings: String, numbers: String, booleans = "") -> bool:
	if not d is Dictionary:
		return false
	for key in strings.split(" ", false):
		if not d.get(key) is String or d[key].length() > 2000 or (key != "notes" and d[key].strip_edges() == ""):
			return false
	for key in numbers.split(" ", false):
		if not d.get(key) is int or abs(d[key]) > 1000000000000000:
			return false
	for key in booleans.split(" ", false):
		if not d.get(key) is bool:
			return false
	return true

static func choices(items) -> bool:
	if not items is Array or items.is_empty():
		return false
	var seen = {}
	for x in items:
		if not x is String or x.strip_edges() == "" or x.to_lower() in seen or x.length() > 60:
			return false
		seen[x.to_lower()] = true
	return true

static func valid(d: Dictionary) -> bool:
	if not fields(d,"","version next_id") or d.version != 1 or d.next_id < 2:
		return false
	var s = d.get("settings")
	if not fields(s,"name currency basis","tax pool split first second","negative sharing"):
		return false
	if not choices(s.get("categories")) or not choices(s.get("units")) or not V.currency_ok(s.currency):
		return false
	for rate in [s.tax,s.pool,s.split]:
		if rate < 0 or rate > 10000:
			return false
	if s.basis not in ["Net profit","Gross profit"]:
		return false
	var ids = {}
	for key in ["employees","products","moves","sales","returns","expenses","budgets"]:
		if not d.get(key) is Array:
			return false
		for row in d[key]:
			if not fields(row,"","id") or row.id < 1 or row.id >= d.next_id or ids.has(row.id):
				return false
			ids[row.id] = key
			if key in ["moves","sales","returns","expenses"] and not V.date_ok(row.get("date")):
				return false
	if d.employees.is_empty():
		return false
	var names = {}
	for e in d.employees:
		if not fields(e,"name role","") or names.has(e.name.to_lower()):
			return false
		names[e.name.to_lower()] = true
	if s.sharing and (s.first == s.second or ids.get(s.first) != "employees" or ids.get(s.second) != "employees"):
		return false
	var stock = {}
	var products = {}
	var codes = {}
	for p in d.products:
		if not fields(p,"name sku category unit notes","price cost qty low","fractional archived"):
			return false
		if p.unit not in s.units or p.sku.to_lower() in codes or p.price < 0 or p.price > V.MAX_PRICE or p.cost < 0 or p.cost > V.MAX_PRICE:
			return false
		if abs(p.qty)>V.MAX_Q or p.low<0 or p.low>V.MAX_Q or (not p.fractional and (p.qty%1000 or p.low%1000)):
			return false
		stock[p.id] = 0
		products[p.id] = p
		codes[p.sku.to_lower()] = true
	var sold = {}
	var lines = {}
	var tokens = {}
	var movements = {}
	var openings = {}
	var costs = {}
	for key in ["sales","returns"]:
		for event in d[key]:
			if not fields(event,"time staff","employee subtotal discount tax total rate") or ids.get(event.employee) != "employees":
				return false
			if not event.get("items") is Array or event.items.is_empty() or event.rate<0 or event.rate>10000:
				return false
			if event.time.length()!=8 or event.time[2]!=":" or event.time[5]!=":" or event.subtotal<0 or event.subtotal>V.MAX_AMOUNT:
				return false
			if key == "sales":
				if not fields(event,"token business currency","discount_rate") or not V.currency_ok(event.currency) or event.discount_rate<0 or event.discount_rate>10000:
					return false
				if tokens.has(event.token) or event.discount!=V.round_div(event.subtotal*event.discount_rate,10000):
					return false
				if event.tax!=V.round_div((event.subtotal-event.discount)*event.rate,10000):
					return false
				tokens[event.token] = true
				sold[event.id] = {}
				lines[event.id] = event
			elif not fields(event,"notes","sale") or not sold.has(event.sale) or event.employee != lines[event.sale].employee or event.date < lines[event.sale].date:
				return false
			var totals = {"subtotal":0,"discount":0,"tax":0,"total":0}
			for line in event.items:
				if not fields(line,"name sku category unit","product qty price cost subtotal discount tax cogs total","fractional"):
					return false
				if not products.has(line.product) or line.qty<=0 or line.qty>V.MAX_Q or (not line.fractional and line.qty%1000):
					return false
				if line.unit != products[line.product].unit or line.price < 0 or line.price>V.MAX_PRICE or line.cost < 0 or line.cost>V.MAX_PRICE:
					return false
				if line.fractional!=products[line.product].fractional or line.discount>line.subtotal:
					return false
				var key_id = str(event.id)+"/"+str(line.product)
				if movements.has(key_id):
					return false
				movements[key_id] = [event.date,line.qty * (-1 if key=="sales" else 1),line.cost,"Sale" if key=="sales" else "Return"]
				if line.total != line.subtotal-line.discount+line.tax or min(line.total,line.tax,line.cogs,line.discount,line.subtotal)<0:
					return false
				if key == "sales":
					if sold[event.id].has(line.product) or line.subtotal != V.round_div(line.price*line.qty,1000) or line.cogs != V.round_div(line.cost*line.qty,1000):
						return false
					sold[event.id][line.product] = line.duplicate()
				else:
					if not sold[event.sale].has(line.product):
						return false
					var left = sold[event.sale][line.product]
					for field in ["unit","name","sku","category","price","cost"]:
						if left[field]!=line[field]:
							return false
					if event.rate!=lines[event.sale].rate or line.qty>left.qty:
						return false
					var net = V.portion(left.subtotal-left.discount,line.qty,left.qty)
					if net!=line.subtotal-line.discount:
						return false
					for field in ["discount","tax","cogs"]:
						if line[field]!=V.portion(left[field],line.qty,left.qty):
							return false
					for field in ["qty","subtotal","discount","tax","cogs","total"]:
						left[field] -= line[field]
						if left[field] < 0 or (left.qty == 0 and left[field] != 0):
							return false
				for field in totals:
					totals[field] += line[field]
			for field in totals:
				if totals[field] != event[field]:
					return false
	for m in d.moves:
		if not fields(m,"kind notes","product qty cost ref") or not stock.has(m.product) or m.cost < 0 or m.cost > V.MAX_PRICE or abs(m.qty)>V.MAX_Q:
			return false
		if m.kind not in ["Opening","Purchase","Adjustment","Cost change","Sale","Return"]:
			return false
		if not products[m.product].fractional and m.qty%1000:
			return false
		if m.kind in ["Sale","Return"]:
			var ref = str(m.ref)+"/"+str(m.product)
			if movements.get(ref)!=[m.date,m.qty,m.cost,m.kind]:
				return false
			movements.erase(ref)
		elif m.ref!=0:
			return false
		if m.kind=="Opening":
			if openings.has(m.product) or m.qty<0:
				return false
			openings[m.product] = true
		if (m.kind=="Cost change" and m.qty!=0) or (m.kind=="Purchase" and m.qty<=0) or (m.kind=="Adjustment" and m.qty==0):
			return false
		if m.kind in ["Opening","Purchase","Cost change"]:
			costs[m.product] = m.cost
		stock[m.product] += m.qty
	if movements:
		return false
	for p in d.products:
		if stock[p.id] != p.qty or not openings.has(p.id) or costs.get(p.id)!=p.cost:
			return false
	for x in d.expenses:
		if not fields(x,"category description","amount employee") or x.category not in s.categories or x.amount<=0 or x.amount>V.MAX_AMOUNT or (x.employee != 0 and ids.get(x.employee) != "employees"):
			return false
	var assigned = {}
	for b in d.budgets:
		if not fields(b,"category month","amount") or b.category not in s.categories or not V.date_ok(b.month+"-01") or b.amount<0 or b.amount>V.MAX_AMOUNT:
			return false
		if assigned.has(b.month+b.category):
			return false
		assigned[b.month+b.category] = true
	return true

func load_data() -> Dictionary:
	original = read(path)
	var current = decode(original)
	if current:
		return current
	# An interrupted rotation can leave only a verified temporary or previous file.
	for suffix in [".previous",".new"]:
		var candidate = decode(read(path+suffix))
		if candidate:
			recovered = true
			warning = "Recovered a saved copy. Check recent records and make a backup in Settings."
			return candidate
	for suffix in ["",".previous",".new"]:
		if FileAccess.file_exists(path+suffix):
			locked = true
			warning = "No valid ledger found. Writes are blocked. Restore a backup in Settings."
	return V.blank()

static func write_verified(file: String, content: String) -> bool:
	var f = FileAccess.open(file, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(content)
	f.flush()
	var ok = f.get_error() == OK
	f.close()
	return ok and read(file) == content

func save(data: Dictionary, restoring = false) -> String:
	if locked and not restoring:
		return warning
	if read(path) != original:
		return "The file changed in another window. Restart Tallydesk before editing."
	if not valid(data):
		return "Data check failed. No changes were saved."
	var content = JSON.stringify(data,"  ",false)
	var tmp = path+".new"
	if not write_verified(tmp, content):
		return "Could not write and verify the file. Check disk space and folder access."
	if FileAccess.file_exists(path):
		var prev = path+".previous"
		if locked or recovered:
			prev = path+".unreadable-"+str(Time.get_unix_time_from_system())
		elif FileAccess.file_exists(prev) and DirAccess.remove_absolute(prev) != OK:
			return "Could not rotate the previous copy."
		if DirAccess.rename_absolute(path,prev) != OK:
			return "Could not preserve the previous ledger."
		if DirAccess.rename_absolute(tmp,path) != OK:
			DirAccess.rename_absolute(prev,path)
			return "Could not install the new ledger."
	elif DirAccess.rename_absolute(tmp,path) != OK:
		return "Could not install the ledger."
	original = content
	locked = false
	recovered = false
	warning = ""
	return ""

func backup(data: Dictionary, target: String) -> String:
	if locked or not valid(data) or FileAccess.file_exists(target):
		return "Choose an unused file name and a valid ledger."
	if not write_verified(target,JSON.stringify(data,"  ",false)):
		return "Backup failed. Check the destination folder."
	return ""
