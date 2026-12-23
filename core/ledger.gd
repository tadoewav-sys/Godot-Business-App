extends RefCounted
## Each command edits an isolated copy. Replacing the live state requires a successful save.
const V = preload("res://core/values.gd")
const Storage = preload("res://core/storage.gd")
var disk
var data: Dictionary
var last_id = 0

func _init(path = "user://ledger.json"):
	disk = Storage.new(path)
	data = disk.load_data()

func commit(d: Dictionary) -> String:
	var err = disk.save(d)
	if err == "":
		data = d
		last_id = d.next_id-1
	return err

func restore(path: String) -> String:
	var d = Storage.decode(Storage.read(path))
	if d.is_empty():
		return "This is not a valid Tallydesk v1 backup. Your records are unchanged."
	var err = disk.save(d,true)
	if err == "":
		data = d
	return err

func new_id(d) -> int:
	d.next_id += 1
	return d.next_id - 1

func employee_name(id) -> String:
	return V.find(data.employees,id).get("name","Unassigned")

func save_settings(changes: Dictionary) -> String:
	var d = data.duplicate(true)
	var s = d.settings
	s.merge(changes,true)
	if s.name.strip_edges().is_empty() or not V.currency_ok(s.currency):
		return "Enter a business name and a three-letter currency code."
	for rate in [s.tax,s.split,s.pool]:
		if rate < 0 or rate > 10000:
			return "Use percentages from 0 to 100 with up to two decimal places."
	if not Storage.choices(s.categories) or not Storage.choices(s.units):
		return "Lists must contain unique, nonempty names up to 60 characters."
	for p in d.products:
		if p.unit not in s.units:
			return p.unit + " is still used by a product."
	for x in d.budgets+d.expenses:
		if x.category not in s.categories:
			return x.category + " is still used by a budget or expense."
	if s.sharing and (s.first==s.second or not V.find(d.employees,s.first) or not V.find(d.employees,s.second)):
		return "Select two different employees to enable sharing."
	return commit(d)

func employee(id, person: String, role: String) -> String:
	var d = data.duplicate(true)
	if not person.strip_edges() or not role.strip_edges():
		return "Enter a name and a role."
	for row in d.employees:
		if row.id != id and row.name.nocasecmp_to(person)==0:
			return "Use a distinct name for each employee."
	var record = V.find(d.employees,id)
	if id == 0:
		record = {"id":new_id(d)}
		d.employees.append(record)
	if not record:
		return "Employee not found."
	record.name = person.strip_edges()
	record.role = role.strip_edges()
	return commit(d)

func movement(d,p,kind,q,cost,date,notes,ref=0):
	p.qty += q
	d.moves.append({"id":new_id(d),"product":p.id,"kind":kind,"qty":q,"cost":cost,"date":date,"notes":notes,"ref":ref})

func product(id, info: Dictionary) -> String:
	var d = data.duplicate(true)
	for key in ["name","sku","category","unit","notes"]:
		info[key] = info[key].strip_edges()
		if not info[key] and key!="notes":
			return "Enter a product name, SKU or barcode, category and unit."
	for item in d.products:
		if item.id!=id and item.sku.nocasecmp_to(info.sku)==0:
			return "That SKU or barcode is already in use."
	if info.unit not in d.settings.units:
		return "Choose an existing unit or add one in Settings."
	if min(info.price,info.cost)<0 or max(info.price,info.cost)>V.MAX_PRICE:
		return "Prices and costs must be 0–1,000,000 with up to two decimal places."
	if info.low<0 or info.low>V.MAX_Q or (not info.fractional and info.low%1000):
		return "Enter a valid low-stock threshold in the selected unit."
	var p = V.find(d.products,id)
	if id == 0:
		if info.qty<0 or info.qty>V.MAX_Q or (not info.fractional and info.qty%1000):
			return "Enter nonnegative opening stock. Enable fractional quantities for decimals."
		p = {"id":new_id(d),"archived":false,"qty":0}
		d.products.append(p)
		movement(d,p,"Opening",info.qty,info.cost,V.today(),"Opening stock")
	else:
		if not p:
			return "Product not found."
		if p.unit!=info.unit or p.fractional!=info.fractional:
			for m in d.moves:
				if m.product==id and m.qty!=0:
					return "This unit has stock history. Keep its original unit and precision, or create a new product."
		if p.cost!=info.cost:
			movement(d,p,"Cost change",0,info.cost,V.today(),"Updated unit cost")
	for key in ["name","sku","category","unit","fractional","cost","price","low","notes"]:
		p[key] = info[key]
	return commit(d)

func archive(id, archived: bool) -> String:
	var d = data.duplicate(true)
	var p = V.find(d.products,id)
	if not p:
		return "Product not found."
	p.archived = archived
	return commit(d)

func adjust(id,kind,q,cost,date,notes) -> String:
	var d = data.duplicate(true)
	var p = V.find(d.products,id)
	if not p or kind not in ["Purchase","Adjustment"]:
		return "Choose a product and movement type."
	if not V.date_ok(date) or date>V.today():
		return "Enter a valid date through today using YYYY-MM-DD."
	if cost<0 or cost>V.MAX_PRICE:
		return "Enter a valid cost per unit with up to two decimal places."
	if q==0 or abs(q)>V.MAX_Q or abs(p.qty+q)>V.MAX_Q or (not p.fractional and q%1000) or (kind=="Purchase" and q<0):
		return "Use a nonzero quantity in this unit. Purchases must be positive. Stock limit is 1,000,000."
	if p.qty+q<0 and q<0 and not d.settings.negative:
		return "This would take stock below zero."
	if kind=="Purchase":
		p.cost = cost
	movement(d,p,kind,q,cost,date,notes)
	return commit(d)

func quote(cart: Dictionary, discount: int) -> Dictionary:
	if cart.is_empty():
		return {"error":"Add a product to the cart."}
	if discount<0 or discount>10000:
		return {"error":"Discount must be 0–100% with up to two decimals."}
	var s = data.settings
	var bill = {"subtotal":0,"tax":0,"discount":0,"total":0,"items":[],"rate":s.tax,"discount_rate":discount,"stock_error":""}
	for id in cart:
		var p = V.find(data.products,id)
		var q = cart[id]
		if not p or p.archived:
			return {"error":"Remove unavailable products before checkout."}
		if not q is int or q<=0 or q>V.MAX_Q or (not p.fractional and q%1000):
			return {"error":"Enter a positive "+("quantity (up to 3 decimals)" if p.fractional else "whole quantity")+" for "+p.name+"."}
		if (q>p.qty and not s.negative) or p.qty-q < -V.MAX_Q:
			bill.stock_error = p.name+" has "+V.qty(p.qty)+" "+p.unit+" available. Reduce the quantity."
		var amount = V.round_div(q*p.price,1000)
		bill.subtotal += amount
		if bill.subtotal>V.MAX_AMOUNT:
			return {"error":"Order exceeds the transaction limit."}
		# Allocate each rounded order-level discount and tax by cumulative differences.
		var discounts = V.round_div(bill.subtotal*discount,10000)
		var taxes = V.round_div((bill.subtotal-discounts)*s.tax,10000)
		var cut = discounts-bill.discount
		var tax = taxes-bill.tax
		bill.discount = discounts
		bill.tax = taxes
		bill.total = bill.subtotal-discounts+taxes
		bill.items.append({"product":id,"name":p.name,"sku":p.sku,"category":p.category,"unit":p.unit,
			"fractional":p.fractional,"qty":q,"price":p.price,"cost":p.cost,"subtotal":amount,
			"discount":cut,"tax":tax,"total":amount-cut+tax,"cogs":V.round_div(q*p.cost,1000)})
	return bill

func checkout(cart: Dictionary, employee_id:int, discount:int, token:String) -> String:
	if token.is_empty():
		return "Missing order reference."
	for sale in data.sales:
		if sale.token == token:
			return "This order has already been saved."
	var bill = quote(cart,discount)
	if bill.has("error"):
		return bill.error
	if bill.stock_error:
		return bill.stock_error
	if not V.find(data.employees,employee_id):
		return "Choose an employee."
	var d = data.duplicate(true)
	bill.erase("stock_error")
	bill.merge({"id":new_id(d),"date":V.today(),"time":Time.get_time_string_from_system(),"employee":employee_id,
		"staff":employee_name(employee_id),"currency":d.settings.currency,"business":d.settings.name,"token":token})
	for line in bill.items:
		var p = V.find(d.products,line.product)
		movement(d,p,"Sale",-line.qty,line.cost,bill.date,"Sale #"+str(bill.id),bill.id)
	d.sales.append(bill)
	return commit(d)

func remaining(sale) -> Dictionary:
	var left = {}
	for item in sale.items:
		left[item.product] = item.duplicate()
	for r in data.returns:
		if r.sale==sale.id:
			for line in r.items:
				var l = left[line.product]
				for field in ["qty","subtotal","discount","tax","total","cogs"]:
					l[field] -= line[field]
				if l.qty==0:
					left.erase(line.product)
	return left

func refund(id, amounts: Dictionary, notes:String) -> String:
	var sale = V.find(data.sales,id)
	if not sale or amounts.is_empty():
		return "Select at least one item to return."
	var left = remaining(sale)
	var d = data.duplicate(true)
	var r = {"id":new_id(d),"date":V.today(),"time":Time.get_time_string_from_system(),"employee":sale.employee,
		"staff":sale.staff,"sale":id,"rate":sale.rate,"notes":notes,"items":[],"subtotal":0,"discount":0,"tax":0,"total":0}
	for pid in amounts:
		var q = amounts[pid]
		if not left.has(pid) or not q is int or q<=0 or q>left[pid].qty or (not left[pid].fractional and q%1000):
			return "Check the quantity and unit. Returns cannot exceed the unreturned balance."
		var line = left[pid]
		var p = V.find(d.products,pid)
		if p.qty+q>V.MAX_Q:
			return "This would exceed the stock limit."
		# Split net and discount independently. The final return gets every remaining cent.
		var net = V.portion(line.subtotal-line.discount,q,line.qty)
		for field in ["discount","tax","cogs"]:
			line[field] = V.portion(line[field],q,line.qty)
		line.subtotal = net+line.discount
		line.total = net+line.tax
		line.qty = q
		r.items.append(line)
		for field in ["subtotal","discount","tax","total"]:
			r[field] += line[field]
		movement(d,p,"Return",q,line.cost,r.date,"Return for #"+str(id)+" "+notes,r.id)
	d.returns.append(r)
	return commit(d)

func budget(month,category,amount) -> String:
	if not V.date_ok(month+"-01") or category not in data.settings.categories or amount<0 or amount>V.MAX_AMOUNT:
		return "Check the month (YYYY-MM), category and nonnegative budget."
	var d = data.duplicate(true)
	for b in d.budgets:
		if b.category==category and b.month==month:
			b.amount = amount
			return commit(d)
	d.budgets.append({"id":new_id(d),"month":month,"category":category,"amount":amount})
	return commit(d)

func expense(date,category,amount,description,person=0) -> String:
	if not V.date_ok(date) or date>V.today() or category not in data.settings.categories:
		return "Select a category and a valid date through today (YYYY-MM-DD)."
	if amount<=0 or amount>V.MAX_AMOUNT or not description.strip_edges():
		return "Enter a positive amount with up to two decimals and a description."
	if person and not V.find(data.employees,person):
		return "Employee not found."
	var d = data.duplicate(true)
	d.expenses.append({"id":new_id(d),"date":date,"category":category,"description":description.strip_edges(),"amount":amount,"employee":person})
	return commit(d)
