extends RefCounted
## This builder only runs when explicitly opening a separate sample shop.
const V = preload("res://core/values.gd")
const Ledger = preload("res://core/ledger.gd")

static func populate(target):
	var b = Ledger.new(target.disk.path)
	var d = V.blank()
	b.data = d
	d.settings.merge({"name":"Juniper Market","tax":650,"sharing":true,"pool":2000,"second":2},true)
	d.employees[0].name = "Alex Reed"
	d.employees.append({"id":b.new_id(d),"name":"Maya Ellis","role":"Associate"})
	var today = V.today()
	var first = V.shift(today,-29)
	for item in [
		["House blend","Coffee","kg",3200,1250,18500,5000],
		["Oat milk","Drinks","L",450,210,4000,5000],
		["Stoneware mug","Home","each",2400,850,6000,8000],
		["Cold brew","Drinks","each",650,215,45000,8000],
		["Matcha powder","Tea","g",16,5,72000,100000],
		["Gift set","Home","each",5400,2100,0,5000],
		["Chamomile tea","Tea","oz",890,320,44000,8000],
		["Linen tote","Home","each",1900,600,29000,5000],
		["Dark roast","Coffee","lb",2100,810,54000,15000],
		["Granola","Pantry","kg",1850,680,37000,10000]]:
		var p = {"id":b.new_id(d),"name":item[0],"category":item[1],"sku":"JM-%04d"%d.next_id,
			"unit":item[2],"fractional":item[2]!="each","price":item[3],"cost":item[4],
			"qty":0,"low":item[6],"archived":false,"notes":""}
		d.products.append(p)
		b.movement(d,p,"Opening",item[5],p.cost,first,"Opening balance")
	var units = [1,3,2,5,2,3,6,4,2,5,4,7,5,3,2,6,3,4,6,5,2,4,3,6,4,7,5,8,6,9]
	for i in 30:
		var date = V.shift(first,i)
		for j in units[i]:
			var cart = {}
			for k in 3:
				var p = d.products[(i*7+j*3+k*2)%10]
				cart[p.id] = (50000 if p.unit=="g" else (1250 if p.fractional else 1000))*(1+(i+j+k)%3)
			var sale = b.quote(cart,500 if j%4==2 else 0)
			sale.erase("stock_error")
			var person = d.employees[(i+j)%2]
			sale.merge({"id":b.new_id(d),"date":date,"time":"%02d:%02d:00"%[9+j,10+(7*j)%48],
				"employee":person.id,"staff":person.name,"token":"demo-"+str(d.next_id),"currency":"USD","business":d.settings.name})
			d.sales.append(sale)
			for line in sale.items:
				for m in d.moves:
					if m.product==line.product and m.kind=="Opening":
						m.qty += line.qty
						break
				d.moves.append({"id":b.new_id(d),"product":line.product,"qty":-line.qty,"cost":line.cost,"date":date,"kind":"Sale","ref":sale.id,"notes":"Sale #"+str(sale.id)})
		if i%3!=0:
			var cat = ["Marketing","Utilities","Supplies","Payroll"][i%4]
			d.expenses.append({"id":b.new_id(d),"date":date,"category":cat,"description":{"Marketing":"Local advertising","Utilities":"Electricity","Supplies":"Packaging","Payroll":"Staff wages"}[cat],"amount":(45+(i*37)%140)*100,"employee":0})
	for category in d.settings.categories:
		d.budgets.append({"id":b.new_id(d),"month":today.left(7),"category":category,"amount":50000 if category!="Rent" else 125000})
	return target.commit(d)
