extends RefCounted

# Never sample from the campaign roster. The two contacts in each
# formation start offset, with an empty field between the two exercises.
const ROSTER := ["","F","U","W","I","FWUI"]
const NAMES := ["脉冲靶舰","回镰艇","铸印重炮","闸翼巡舰","巡光哨舰","双舰轮战"]
const THEMES := ["输出测试","双向绕袭","三次烙印","移动闸门","扇扫锁定","两组编队"]
const MOVE := [
	"向靶舰射击，首次命中后开始统计伤害。",
	"镰刃沿椭圆飞出，再从另一侧收回。",
	"三次记录你的位置，按顺序落下重锤。",
	"两段闸墙向前推进，中间留出缺口。",
	"黄光扫过时开始锁定。四格全亮后连射三发。",
	"先迎战回镰艇与闸翼巡舰，再迎战铸印重炮与巡光哨舰。"]
const COUNTER := [
	"切换阵营与层数，对比伤害来源。",
	"穿过刃后的空当，趁它收刀时追击。",
	"持续移动，绕开旧印。最后一锤落下时反击。",
	"穿过缺口或绕过闸墙两端，从侧后方开火。",
	"飞出光扇让锁定消退。四格亮满后横移避开红线。",
	"从闸门穿过后留意回镰，躲避扫描时别折回旧印。"]
const TONES := ["78dedb","92e0c6","ffb065","c5b1fc","f1d986","99ceff"]
# Hit points, damage, radius and attack period in simulation ticks.
const HULLS := {
	"F":[NAMES[1],520,18.0,52,221],
	"U":[NAMES[2],640,14.0,59,242],
	"W":[NAMES[3],605,17.0,64,258],
	"I":[NAMES[4],505,11.0,50,192]}
const READY := 54
const DISK_DELAY := 63
const STAMP_STEP := 26
const STAMP_RADIUS := 110.0
const RETURN_TIME := 106
const EDGE := 38.0
const SLIDE := 13.0
const GAP := 156.0
const RAIL := 17.0
const RANGE := 1560.0
const FOV := 0.265
const SCAN := 102
const ACQUIRE := 26
const FIXED := 29
const BURST_STEP := 8

static func description(key: String) -> String:
	var id := ROSTER.find(key)
	return COUNTER[id] if id>0 else ""

static func sweep(side: int,t: float) -> float:
	return side*lerpf(-0.65,0.65,smoothstep(0,1,t))
