extends "res://src/render/VectorInk.gd"
# Local drawing tools shared by the port and the archives. Keep very bright
# metal confined to a few light-catching edges. An interactive frame is lit
# by its owner, separate from the static hardware.
const VOID := Color("030a13")
const SHELL := Color("0b192b")
const BLUE := Color("3c607d")
const COLD := Color("88bbd9")
const BRASS := Color("ceab77")
const GLASS := Color("88e8ef")
const ICE := Color("daf9ff")

func film(b: Rect2, a: Color, d: Color, across := false) -> void:
	var p := b.position
	var q := b.end
	var j := Vector2(p.x,q.y) if across else Vector2(q.x,p.y)
	var k := Vector2(q.x,p.y) if across else Vector2(p.x,q.y)
	strip(p,j,a,a,true)
	strip(k,q,d,d,false)

func tick(p: Vector2, w: float, h: float, ink: Color) -> void:
	var x := Vector2(w,0)
	var y := Vector2(0,h)
	tri(p-x,p-y,p+y,ink,ink.lightened(0.30),ink.darkened(0.35))
	tri(p+x,p-y,p+y,ink.darkened(0.20),ink.lightened(0.30),ink.darkened(0.35))

func rule(x: float, y: float, w: float, ink := BLUE, peak := 0.32) -> void:
	var a := Vector2(x,y)
	var b := a+Vector2(w,0)
	var m := a.lerp(b,peak)
	strip(a,a+Vector2.DOWN*1.6,Color(ink,0),Color(ink,0),true)
	strip(m,m+Vector2.DOWN*1.6,ink,ink,false)
	strip(b,b+Vector2.DOWN*1.6,Color(ink,0),Color(ink,0),false)

# Asymmetric armoured rail and a thin return flange. The open ends are
# intentional so a column never looks like a larger version of a card.
func console(b: Rect2, ink := BRASS, right := false) -> void:
	var top := b.position
	var foot := b.end
	var x := foot.x if right else top.x
	var dx := -1 if right else 1
	var u := Vector2(dx,0)
	var a := Vector2(x,top.y)
	var z := Vector2(x,foot.y)
	film(b,Color("13283bdd"),Color("071422be"))
	film(Rect2(top,Vector2(b.size.x,77)),Color(ink,0.072),Color(ink,0))
	film(Rect2(a+u*6,Vector2(dx*15,b.size.y)),Color(VOID,0.58),Color(VOID,0),true)
	film(Rect2(a,Vector2(dx*6,b.size.y)),Color("33516a"),Color("071726"))
	edge(a+u*6,z+u*6,Color(BLUE,0.55),1.2)
	edge(a+u,z+u,Color("527994"),1.3)
	edge(a,a+u*b.size.x,Color("577387"),1.5)
	edge(z,z+u*b.size.x,Color(BLUE,0.78),1.6)
	for s: int in [-1,1]:
		var p := a if s<0 else z
		var v := Vector2(0,-s)
		var t := p+v*40
		tri(p,t,p+u*40,BLUE,VOID,SHELL)
		edge(t,p+u*40,Color(ink,0.78),1.6)
		edge(p+v*23,p+u*23,Color(COLD,0.74),3)
		edge(p,p+u*13,ink,2.5)
		edge(p,p+v*13,ink,2.5)
		for j in 3:
			var h := p+v*(52+j*7)
			edge(h,h+u*4,Color(ink,0.68),2.0)
	edge(a+u*40,a+u*124,Color(ink,0.84),2.2)
	halo(a+u*51,26,Color(ink,0.43),3.8)
	flush()

func etching(b: Rect2, ink: Color, bright: bool) -> void:
	film(b,Color(ink,0.23 if bright else 0.105),Color(ink,0),true)
	var v := b.position+Vector2(2,b.size.y*0.5)
	var bar := Vector2.DOWN*(b.size.y*0.37)
	edge(v-bar,v+bar,ink,2.5 if bright else 1.4)
	tick(v,4.5,7.2,ink)
	rule(b.position.x,b.end.y,b.size.x,Color(ink,0.40 if bright else 0.16))
	flush()
