extends RefCounted

# Each entry pairs a rule with the edge case pilots see in flight.
const TOPICS := [
	[["破盾","护盾先承受伤害。一次攻击击穿护盾时，超出护盾的部分减半，再从护甲扣除。","还剩 50 点护盾时受到 70 点伤害，护盾归零，护甲损失 10 点。下一击若仍无盾，护甲承受全部伤害。"],
	["Shield break","Shields absorb the hit first. When a hit breaks the shield, only half of the excess reaches armor.","With 50 shield, a hit for 70 costs 10 armor. If the next hit arrives before shields recover, it deals full damage to armor."]],
	[["冲撞伤害","激活破阵舰团后，带盾撞击以护盾上限的 40% 加当前护盾的 60% 为基数，再乘破阵倍率。速度从 300 升至 1000 时，速度增伤从 0 平滑升至 20%。","精准冲撞再提高 20%。连撞从第二撞起每段增加 20%，第五撞达到 80%。速度、精准冲撞、连撞与完美漂移的倍率相乘。"],
	["Ram damage","With Vanguard and shields up, start with 40% of maximum shield plus 60% of current shield. Apply the Vanguard multiplier. The speed bonus rises smoothly from 0 at 300 to 20% at 1000.","A precise ram adds 20%. Each hit after the first adds 20% to the chain bonus, up to 80% on hit five. Speed, precision, chain and perfect drift multiply together."]],
	[["精准冲撞","激活破阵舰团，带盾点火后 0.15 秒内撞中敌舰。以撞击方向为正前方，清除半径 120 像素内前半圆的普通弹。周围 125 像素内的其他敌舰受到 35% 基础撞击伤害。","无损勋环另发一道全向冲击波，半径为 320 像素，精锐为 440 像素。瞬接齿环可在精准冲撞时回复燃料。"],
	["Precise ram","With Vanguard and shields up, ram within 0.15s of ignition. Clear ordinary shots in a 120 px semicircle facing the impact. Other hulls within 125 px take 35% of base ram damage.","The shockwave module adds a full circle with a radius of 320 px, or 440 px at elite. A separate fuel module rewards precise rams."]],
	[["定向弹射","破阵带盾冲刺撞中后，获得 0.4 秒受击保护。弹开后 0.6 秒内朝新方向再次点火，可冲向另一艘敌舰，也可回撞原目标。每次点火都消耗燃料。","相隔不超过 1.75 秒的有效撞击可组成连撞，最多 5 段。回撞同一目标须重新定向弹射。冲刺撞击回盾 3%，精准冲撞回盾 5%，共用 0.8 秒冷却。"],
	["Rebound","A successful shielded Vanguard dash ram grants 0.4s of protection. Ignite again within 0.6s of bouncing to change course. You can hit the same hull or a new one. Each ignition costs fuel.","Chain up to five hits within 1.75s of each other. Returning to the same hull requires a rebound. Dash rams restore 3% shield and precise rams restore 5%, sharing a 0.8s cooldown."]],
	[["透支点火","燃料距离点火消耗还差 5 点以内时，仍能点火一次。透支期间不能再次点火。","松开加力后，燃料按正常的 0.5 秒等待恢复。补充的燃料先偿还欠额，余量才计入油表。"],
	["Fuel reserve","You can ignite once when up to 5 fuel short. You cannot ignite again until you repay the shortfall.","Regeneration has the normal 0.5s delay after thrust. Fuel restores the missing amount first, then fills the gauge."]],
	[["尾迹拦截","尾迹可挡普通弹，每次拦截消耗耐久。光束、爆区和波环会穿过尾迹。激活彗尾航社后，累计每拦截 3 发回复 4 点燃料。","回油冷却 0.5 秒。冷却期间仍累计拦截数，错过的回复不会补发。同一瞬间挡下多组，也只回油一次。"],
	["Trail interception","Ordinary shots wear down the trail as it blocks them. Beams, blasts and rings pass through. With Comet, every third block restores 4 fuel.","Fuel recovery has a 0.5s cooldown. Blocks still count during cooldown, but missed rewards do not carry over. Simultaneous groups pay once."]],
	[["副弹","连珠进阶和虚席引擎都能让主炮发射副弹。每枚副弹造成本次主炮发射伤害的 40%，计入精准、超频、热量和漂移增伤。","本次主炮发射伤害为 20 时，每枚副弹造成 8 点伤害。主炮命中后结算的暴击、折盾附伤不计入副弹。"],
	["Side shots","Advanced Volley and the drift engine add side shots. Each deals 40% of the gun’s damage at launch, including Focus, overdrive, heat and drift bonuses.","A shot worth 20 at launch gives each side shot 8 damage. Critical hits and shield damage added on direct impact do not carry over."]],
	[["超频","满能量时启动超频，立即可以开火。借时者进阶后，至少 25 点能量即可启动，时长按能量比例计算。未满能量启动时沿用当前射击间隔。","超频期间锁定热量。超频结束时保持当前热量，之后按正常规则积热或冷却。"],
	["Overdrive","At full charge, the gun can fire immediately on activation. Advanced Chronos allows activation from 25 energy. Partial charge scales duration and keeps the current firing interval.","Overdrive locks heat. When it ends, heat stays at its current level and normal heating and cooling resume."]],
	[["叠层","同一效果同时命中多个符合条件的阵营时，各自获得完整层数。同一阵营有多枚徽记，也只结算一次。","例如搭档同时拥有已激活的精准、连珠和借时者，折时帆为每个阵营增加 3 层时，一次触发共增加 9 层。"],
	["Stack awards","When an effect targets several eligible factions, each receives its full award. Multiple copies of the same badge still count as one recipient.","If the partner has active Focus, Volley and Chronos, a grant of 3 stacks to each adds 9 stacks in one trigger."]],
	[["离港结算","压舱水柜先付款，余款造船厂再按每 2 点一笔结算。普通结算最多两笔，复调航令重复时另付一笔。结算后的余款清零。","离港前有 4 点资金，压舱水柜成功叠层并花费 2 点。普通余款造船厂可再支付 2 点，为层数最低的已激活大阵营增加 8 层。"],
	["Launch spending","Ballast pays first. Drydock uses the remaining credits in pairs, up to two payments. A repeat from Duet costs one more pair. Unspent credits expire.","Start with 4 credits. A successful Ballast effect costs 2. Standard Drydock spends the last 2 to give 8 stacks to the active major faction with the fewest stacks."]]
]
