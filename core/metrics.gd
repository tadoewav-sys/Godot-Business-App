extends RefCounted
const V = preload("res://core/values.gd")

static func summary(d, start, end, employee=0, product=0, category="") -> Dictionary:
	var r = {"revenue":0,"discount":0,"tax":0,"collected":0,"cogs":0,"expenses":0,"gross":0,"net":0,
		"count":0,"refunds":0,"returned":0,"staff":{},"days":{},"rows":[],"spending":[],"stock":[],"value":0}
	for e in d.employees:
		if not employee or employee==e.id:
			r.staff[e.id] = {"name":e.name,"count":0,"revenue":0,"cogs":0,"returns":0}
	for kind in ["sales","returns"]:
		var signum = 1 if kind=="sales" else -1
		for event in d[kind]:
			if event.date<start or event.date>end or (employee and employee!=event.employee):
				continue
			var person = r.staff[event.employee]
			var matched = false
			for line in event.items:
				if (product and product!=line.product) or (category and category!=line.category):
					continue
				matched = true
				var revenue = signum*(line.subtotal-line.discount)
				var day = r.days.get_or_add(event.date,{"revenue":0,"expenses":0})
				day.revenue += revenue
				r.revenue += revenue
				r.discount += signum*line.discount
				r.tax += signum*line.tax
				r.collected += signum*line.total
				r.cogs += signum*line.cogs
				person.revenue += revenue
				person.cogs += signum*line.cogs
				if signum<0:
					r.returned += line.total
				r.rows.append({"event":event,"line":line,"sign":signum})
			if matched:
				if signum>0:
					r.count += 1
					person.count += 1
				else:
					r.refunds += 1
					person.returns += 1
	for x in d.expenses:
		if x.date>=start and x.date<=end and (not employee or employee==x.employee):
			r.expenses += x.amount
			r.spending.append(x)
			var day = r.days.get_or_add(x.date,{"revenue":0,"expenses":0})
			day.expenses += x.amount
	r.gross = r.revenue-r.cogs
	r.net = r.gross-r.expenses
	# Dates filter movement; stock is the balance at the end of the range.
	var by_id = {}
	for p in d.products:
		if (product and product!=p.id) or (category and category!=p.category):
			continue
		by_id[p.id] = {"p":p,"opening":0,"change":0,"closing":0,"cost":0,"value":0,"seen":false}
	for m in d.moves:
		if m.date>end or not by_id.has(m.product):
			continue
		var row = by_id[m.product]
		row.seen = true
		if m.date<start:
			row.opening += m.qty
		else:
			row.change += m.qty
		if m.kind in ["Opening","Purchase","Cost change"]:
			row.cost = m.cost
	for row in by_id.values():
		if not row.seen:
			continue
		row.closing = row.opening+row.change
		row.value = V.round_div(row.closing*row.cost,1000)
		r.value += row.value
		r.stock.append(row)
	return r

static func budgets(d,month) -> Dictionary:
	var result = {}
	for c in d.settings.categories:
		result[c] = {"limit":0,"actual":0,"set":false}
	for b in d.budgets:
		if b.month==month:
			result[b.category].limit = b.amount
			result[b.category].set = true
	for x in d.expenses:
		if x.date.left(7)==month:
			result[x.category].actual += x.amount
	return result

static func shares(d,r) -> Dictionary:
	var s = d.settings
	if not s.sharing:
		return {}
	var basis = r.net if s.basis=="Net profit" else r.gross
	var pool = V.portion(maxi(0,basis),s.pool,10000)
	var first = V.portion(pool,s.split,10000)
	return {s.first:first,s.second:pool-first}
