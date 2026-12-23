extends Control
const U = preload("res://ui/widgets.gd")
const V = preload("res://core/values.gd")
var days = []
var sales = []
var expenses = []
var hover = -1
var currency = ""
var blue = Color("456bf3")
var amber = Color("f29946")

func configure(metrics,count,code):
	currency = code
	custom_minimum_size.y = 188
	for i in count:
		var date = V.shift(V.today(),i-count+1)
		days.append(V.short_date(date))
		var totals = metrics.days.get(date,{"revenue":0,"expenses":0})
		sales.append(totals.revenue)
		expenses.append(totals.expenses)
	mouse_exited.connect(func(): hover = -1; queue_redraw())

func _gui_input(event):
	if event is InputEventMouseMotion and size.x>80:
		hover = clampi(roundi((event.position.x-48)/(size.x-68)*(days.size()-1)),0,days.size()-1)
		tooltip_text = days[hover]+"\nRevenue   "+V.money(sales[hover],currency)+"\nExpenses   "+V.money(expenses[hover],currency)
		queue_redraw()

func axis(cents):
	var v = cents/100.0
	if absf(v)>=1000000:
		return str(snappedf(v/1000000,0.1))+"m"
	if absf(v)>=1000:
		return str(snappedf(v/1000,0.1))+"k"
	return String.num(v,2)

func _draw():
	if days.is_empty() or size.x<90:
		return
	var hi = max(0,sales.max(),expenses.max())
	var lo = min(0,sales.min())
	var empty = hi==0 and lo==0
	var span = 40000.0 if empty else float(hi-lo)
	var step = pow(10.0,floor(log(span/4.0)/log(10.0)))
	step *= ceil(span/(step*4))
	var top = ceil(hi/step)*step
	var bottom = floor(lo/step)*step
	if empty:
		top = step*4
	var height = size.y-40
	var width = size.x-68
	var dx = width/(days.size()-1)
	var divisions = int(round((top-bottom)/step))
	for j in divisions+1:
		var y = 12+height*j/divisions
		draw_string(U.font(),Vector2(0,y+4),axis(top-j*step),HORIZONTAL_ALIGNMENT_RIGHT,39,11,U.SUBTLE)
		draw_dashed_line(Vector2(48,y),Vector2(size.x-20,y),U.BORDER,1,4)
	var ticks = mini(days.size(),7 if width>410 else 5)
	for i in ticks:
		var j = roundi(float(i)*(days.size()-1)/(ticks-1))
		draw_string(U.font(),Vector2(48+j*dx-30,size.y-4),days[j],HORIZONTAL_ALIGNMENT_CENTER,60,11,U.MUTED)
	for series in [sales,expenses]:
		var c = blue if is_same(series,sales) else amber
		var pts = PackedVector2Array()
		for j in series.size():
			pts.append(Vector2(48+j*dx,12+height*(top-series[j])/(top-bottom)))
		if not empty:
			var path = PackedVector2Array([pts[0]])
			for i in pts.size()-1:
				var a = pts[i]
				var b = pts[i+1]
				for k in range(1,13):
					path.append(a.bezier_interpolate(a+Vector2(dx*0.39,0),b-Vector2(dx*0.39,0),b,k/12.0))
			if c==blue:
				for i in path.size()-1:
					var a = path[i]
					var b = path[i+1]
					var base = height+12.5
					draw_polygon(PackedVector2Array([a,b,Vector2(b.x,base),Vector2(a.x,base)]),
						PackedColorArray([Color(c,0.16),Color(c,0.16),Color(c,0.01),Color(c,0.01)]))
			draw_polyline(path,c,2.6,true)
			if hover>=0:
				draw_line(pts[hover],Vector2(pts[hover].x,height+12),Color(c,0.3),1)
				draw_circle(pts[hover],5,U.WHITE,true,-1,true)
				draw_circle(pts[hover],3.6,c,true,-1,true)
	if empty:
		draw_string(U.font(550),Vector2(32,12+height*0.5+4),"No activity in this period",HORIZONTAL_ALIGNMENT_CENTER,size.x-32,14,U.MUTED)
