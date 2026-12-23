extends RefCounted
const U = preload("res://ui/widgets.gd")
const V = preload("res://core/values.gd")
const M = preload("res://core/metrics.gd")
const Files = preload("res://core/files.gd")
var app
var db
var body
var d

func render():
	pass

func cash(n):
	return V.money(n,d.settings.currency)

func heading(title,subtitle):
	var h = U.row(body,10)
	var left = U.fill(U.col(h,4))
	U.label(left,title,28,U.INK,710,true)
	U.label(left,subtitle,14,U.MUTED,460,true)
	var actions = U.row(h,10)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return actions

func section(parent,title):
	var h = U.row(parent,6)
	U.label(h,title,17,U.INK,650,true)
	return h

func total(parent,title,amount,bold=false,color=U.INK):
	var h = U.row(parent)
	U.cell(h,title,1,U.INK if bold else U.MUTED,620 if bold else 470,16 if bold else 14)
	U.label(h,cash(amount),18 if bold else 14,color,670 if bold else 550)

func people(include_all=false,first="All employees"):
	var result = [first] if include_all else []
	for person in d.employees:
		result.append(person.name)
	return result

func staff_id(index,optional=false):
	if optional and index==0:
		return 0
	return d.employees[index-1 if optional else index].id

func search_field(parent,hint):
	var input = U.edit(parent,"",hint)
	input.clear_button_enabled = true
	return input

func categories():
	var result = []
	for p in d.products:
		if not p.category in result:
			result.append(p.category)
	result.sort()
	return result

func summary_card(parent,title,value,caption,key,fg,bg):
	var box = U.card(parent,16,8)
	var top = U.row(box,9)
	U.tile(top,key,fg,bg,32)
	U.cell(top,title,1,U.MUTED,560,13)
	U.label(box,value,25 if value.length()<12 else 19,U.INK,690,true)
	U.label(box,caption,12,U.MUTED,470,true)

func stock_badge(box,p):
	if p.archived:
		U.badge(box,"Archived",U.MUTED,U.CANVAS)
	elif p.qty<=0:
		U.badge(box,"Out of stock",U.RED,U.ROSE)
	elif p.qty<=p.low:
		U.badge(box,"Low stock",U.ORANGE,U.PEACH)
	else:
		U.badge(box,"In stock")

func export_file(key,rows):
	var path = Files.csv(key,rows)
	if path:
		app.notify("Saved to exports/"+path.get_file())
	else:
		app.error("Export failed. Check the data folder and available disk space.")

func pager(parent,count,index,limit,change):
	if count<=limit:
		return
	var bar = U.row(parent)
	U.cell(bar,"%d–%d of %d" % [index*limit+1,mini(count,(index+1)*limit),count],1,U.MUTED,470,13)
	U.button(bar,"Previous",change.bind(index-1),"ghost","chevron-left").disabled = index==0
	U.button(bar,"Next",change.bind(index+1),"ghost","chevron-right").disabled = (index+1)*limit>=count

func receipt_header(parent,sale):
	U.label(parent,sale.business,18,U.INK,680,true)
	U.paragraph(parent,"Receipt #"+str(sale.id)+"   ·   "+sale.date+" "+sale.time+"   ·   "+sale.staff,13)

func receipt_lines(parent,sale):
	var code = sale.get("currency",d.settings.currency)
	for line in sale.items:
		var h = U.row(parent)
		var left = U.fill(U.col(h,2))
		U.cell(left,line.name,1,U.INK,610,14)
		U.cell(left,V.qty(line.qty)+" "+line.unit+" × "+V.money(line.price,code),1,U.MUTED,470,13)
		U.label(h,V.money(line.subtotal,code),14,U.INK,560)
	U.line(parent)
	for pair in [["Subtotal",sale.subtotal],["Discount",-sale.discount],["Tax ("+V.decimal(sale.rate,2,true)+"%)",sale.tax],["Total",sale.total]]:
		var h = U.row(parent)
		U.cell(h,pair[0],1,U.MUTED)
		U.label(h,V.money(pair[1],code),18 if pair[0]=="Total" else 14,U.INK,620)

func save_receipt(sale):
	var file = Files.receipt(sale)
	if file:
		app.notify("Saved in receipts/"+file.get_file()+". Open in a browser to print.")
	else:
		app.error("Could not save the receipt. Check folder permissions.")
