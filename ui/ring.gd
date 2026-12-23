extends Control
const U = preload("res://ui/widgets.gd")
var counts = [0,0,0]
var colors = [Color("2ab695"),Color("f5ab46"),Color("ee6b7e")]

func _draw():
	var n = counts[0]+counts[1]+counts[2]
	var center = size/2
	var r = minf(size.x,size.y)/2-10
	if r<5:
		return
	draw_arc(center,r,0,TAU,96,Color("edf1f7"),14,true)
	var start = -PI/2
	for i in 3:
		if counts[i]:
			var end = start+TAU*counts[i]/n
			var gap = 0.02 if counts[i]<n else 0.0
			draw_arc(center,r,start+gap,end-gap,96,colors[i],14,true)
			start = end
	draw_string(U.font(690),Vector2(0,center.y+3),str(n),HORIZONTAL_ALIGNMENT_CENTER,size.x,26,U.INK)
	draw_string(U.font(),Vector2(0,center.y+20),"Products",HORIZONTAL_ALIGNMENT_CENTER,size.x,11,U.MUTED)
