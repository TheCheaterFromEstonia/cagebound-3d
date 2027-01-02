extends Control
# Original broadcast graphics. All shapes use a 100-unit square.
var kind=""
var ink=Color.WHITE
var fill=Color("11121b")
func poly(points,color):
	var verts=PackedVector2Array()
	for i in range(0,points.size(),2):
		verts.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(verts,color)
	verts.append(verts[0])
	draw_polyline(verts,color,1.,true)

func stroke(points,color,width=4.):
	var verts=PackedVector2Array()
	for i in range(0,points.size(),2):
		verts.append(Vector2(points[i],points[i+1]))
	draw_polyline(verts,color,width,true)

func octagon(r,color):
	var verts=PackedVector2Array()
	for i in 8: verts.append(Vector2(50,50)+Vector2.RIGHT.rotated((i+.5)*PI/4)*r)
	draw_colored_polygon(verts,color)
	verts.append(verts[0])
	draw_polyline(verts,color,1.,true)

func _draw():
	draw_set_transform(Vector2.ZERO,0.,size/100.)
	match kind:
		"cage":
			octagon(52,ink)
			octagon(46,fill)
			poly([18,30,80,30,75,42,38,42,32,58,66,58,62,70,14,70,14,59,25,30],ink)
			poly([47,45,87,45,81,56,42,56],ink)
		"belt":
			poly([0,31,30,27,70,27,100,31,100,69,70,73,30,73,0,69],fill)
			for x in [5,77]:
				draw_rect(Rect2(x,36,18,28),ink)
				draw_rect(Rect2(x+3,39,12,22),fill)
				draw_rect(Rect2(x+6,42,6,16),ink)
			octagon(38,fill)
			octagon(34,ink)
			octagon(30,fill)
			octagon(27,ink)
			poly([50,28,56,42,72,44,60,55,64,71,50,62,36,71,40,55,28,44,44,42],fill)
		"glove":
			poly([21,71,11,45,16,24,30,10,57,6,75,15,85,33,81,45,62,50,51,43,41,50,54,56,72,53,81,47,90,54,86,67,69,79],ink)
			poly([22,76,68,84,66,97,20,91],ink)
			stroke([25,36,30,22,47,16],fill,5)
			stroke([25,63,38,69,58,71],fill,4)
		"rank":
			for i in [0,1,2]:
				poly([10,32+i*21,50,9+i*21,90,32+i*21,90,47+i*21,50,24+i*21,10,47+i*21],ink)
		"gym":
			draw_rect(Rect2(7,44,86,12),ink)
			for x in [4,82]: draw_rect(Rect2(x,31,14,38),ink)
			for x in [21,62]: draw_rect(Rect2(x,18,17,64),ink)
		"cash":
			for i in [2,1,0]:
				var y=i*12
				draw_rect(Rect2(5,15+y,90,46),fill)
				draw_rect(Rect2(5,15+y,90,46),ink,false,5)
			draw_circle(Vector2(50,38),14,ink)
			for x in [17,76]: draw_rect(Rect2(x,34,7,8),ink)
		"bolt":
			poly([48,3,87,3,62,39,85,39,27,98,40,54,14,54],ink)
		"star":
			poly([50,4,64,35,98,38,72,60,79,94,50,76,21,94,28,60,2,38,36,35],ink)
		"settings":
			for i in 3:
				var y=21+29*i
				draw_rect(Rect2(6,y-3,88,6),ink)
				var center=Vector2(70 if i==1 else 33,y)
				draw_circle(center,14,fill)
				draw_circle(center,11,ink)
				draw_circle(center,5,fill)
		"rival":
			poly([38,9,47,41,32,51,43,63,28,88,6,62,13,39],ink)
			poly([62,9,53,41,68,51,57,63,72,88,94,62,87,39],ink)
		"plus":
			draw_rect(Rect2(13,44,74,12),ink)
			draw_rect(Rect2(44,13,12,74),ink)
