extends RefCounted
const V = preload("res://core/values.gd")
const Storage = preload("res://core/storage.gd")

static var base_dir = "user://"
static func destination(folder,prefix,extension):
	var dir = ProjectSettings.globalize_path(base_dir+folder)
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:
		return ""
	var stem = dir.path_join(prefix+"-"+Time.get_datetime_string_from_system().replace(":","-"))
	var path = stem+extension
	var n = 1
	while FileAccess.file_exists(path):
		path = stem+"-"+str(n)+extension
		n += 1
	return path

static func safe(text):
	var s = str(text)
	if not s.strip_edges().is_empty() and s.strip_edges()[0] in ["=","+","-","@"]:
		return "'"+s
	return s

static func csv(key,rows):
	var path = destination("exports",key,".csv")
	if not path:
		return ""
	var content = "\ufeff"
	for row in rows:
		var cells = PackedStringArray()
		for item in row:
			cells.append("\""+str(item).replace("\"","\"\"")+"\"")
		content += ",".join(cells)+"\r\n"
	return path if Storage.write_verified(path,content) else ""

static func inventory(products):
	var rows = [["SKU","Product","Category","Unit","Fractional","Price","Unit cost","On hand","Threshold","Value","Archived","Notes"]]
	for p in products:
		rows.append([safe(p.sku),safe(p.name),safe(p.category),safe(p.unit),p.fractional,V.decimal(p.price),V.decimal(p.cost),V.qty(p.qty),V.qty(p.low),V.decimal(V.round_div(p.qty*p.cost,1000)),p.archived,safe(p.notes)])
	return rows

static func receipt(sale):
	var file = destination("receipts","sale-"+str(sale.id),".html")
	if not file:
		return ""
	var html = """<!doctype html><html><meta charset="utf-8"><title>Receipt #%d</title>
<style>body{font:15px/1.5 system-ui;max-width:410px;margin:36px auto;padding:12px;color:#182338}
h2{text-align:center}table{width:100%%;border-collapse:collapse}td{padding:9px 0;border-bottom:1px dashed #aaa}td+td{text-align:right}
small{color:#456}footer{text-align:center;margin-top:25px}@media print{body{margin:0 auto}}</style>""" % sale.id
	html += "<h2>"+sale.business.xml_escape()+"</h2><p>Receipt #%d<br>%s %s<br>Served by %s</p><table>" % [sale.id,sale.date,sale.time.xml_escape(),sale.staff.xml_escape()]
	for line in sale.items:
		html += "<tr><td>%s<br><small>%s %s × %s</small></td><td>%s</td></tr>" % [line.name.xml_escape(),V.qty(line.qty),line.unit.xml_escape(),V.money(line.price,sale.currency),V.money(line.subtotal,sale.currency)]
	for pair in [["Subtotal",sale.subtotal],["Discount",-sale.discount],["Tax ("+V.decimal(sale.rate,2,true)+"%)",sale.tax],["Total",sale.total]]:
		html += "<tr><td>"+pair[0]+"</td><td>"+V.money(pair[1],sale.currency)+"</td></tr>"
	html += "</table><footer>Thank you for your business.</footer></html>"
	return file if Storage.write_verified(file,html) else ""

static func sales(events,selected=[]):
	var rows = [["Date","Time","Type","Entry","Original sale","Employee","SKU","Product","Category","Quantity","Unit","Price","Subtotal","Discount","Revenue","Tax","Total","COGS","Notes"]]
	var items = selected.duplicate()
	for event in events:
		for line in event.items:
			items.append({"event":event,"line":line,"sign":-1 if event.has("sale") else 1})
	for item in items:
		var e = item.event
		var l = item.line
		var k = item.sign
		rows.append([e.date,safe(e.time),"Sale" if k>0 else "Return",e.id,e.get("sale",e.id),safe(e.staff),safe(l.sku),safe(l.name),safe(l.category),
			V.qty(l.qty*k),safe(l.unit),V.decimal(l.price),V.decimal(l.subtotal*k),V.decimal(l.discount*k),V.decimal((l.subtotal-l.discount)*k),V.decimal(l.tax*k),V.decimal(l.total*k),V.decimal(l.cogs*k),safe(e.get("notes",""))])
	return rows

static func expenses(db,entries):
	var rows = [["Date","Entry","Category","Amount","Description","Employee"]]
	for x in entries:
		rows.append([x.date,x.id,safe(x.category),V.decimal(x.amount),safe(x.description),safe(db.employee_name(x.employee))])
	return rows

static func balances(stock):
	var rows = [["SKU","Product","Category","Unit","Opening","Change","Closing","Unit cost","Value","Archived"]]
	for row in stock:
		var p = row.p
		rows.append([safe(p.sku),safe(p.name),safe(p.category),safe(p.unit),V.qty(row.opening),V.qty(row.change),V.qty(row.closing),V.decimal(row.cost),V.decimal(row.value),p.archived])
	return rows
