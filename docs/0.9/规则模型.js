// Offline examples of confirmed room events. One step may represent several combat ticks.
const VoyageModel = (() => {
  "use strict";
  const groups = [[], [1,2], [2,2], [2,3], [2], [3,3], [3,3], [3,4], [2],
    [4,4], [4,4], [4,4], [4,5], [5,5], [3], [4]];
  const names = ["","前哨巡防","侧翼交锋","外围防线","第一哨站","深空走廊","折跃突袭","联合舰队",
    "第二哨站","轨道封锁","碎星海沟","精英巡防","折跃合围","终末卫队","第三哨站","终焉星域"];
  const bosses = {
    4: {name: "逐光鳐", tiers: [54], base: 2580, curve: 172, level: 3, cards: ["隔舱准线","熔点公约","拦星帷幕","半月棱镜","退火余晖","迟到的钟声","复写航迹","彗芯弹匣","蓝光索引","余烬偏导","远港账簿","虚席引擎","第二次发现","第十道刻痕","弓形激波","静默半径","开炉重锤","引潮锚","断章黑匣","银弧风帆"]},
    8: {name: "提灯水母", tiers: [55], base: 2490, curve: 320, level: 5, cards: ["双星授时","裂谷龙骨","应力装甲","孪生频段","异构摇篮","回环星门","盾缘抄本","破晓残片","长昼归档","遗言译码","拦潮笛","蓝焰税契","寒炉铭文","清仓委托","日蚀计量","满弦时计","同源编钟","迟燃新星","双向沙漏","余温转写"]},
    14: {name: "衔尾天龙", tiers: [67,32], base: 2600, curve: 2096, level: 6, cards: ["秒蚀针","盈月井","量子栈桥","群峰议席","切线骑枪","复燃菌落","联营委托","孤脉连星","无损勋环","双面石版","半仓远日","海退之后","遍野星火","定向遗迹","门后余光","三声部","反照之矢","五色航迹","余款造船厂","引彗线"]},
    15: {name: "零时天文钟", tiers: [68,34], base: 2430, curve: 2927}
  };
  const slots = "ABCD";
  const pay = w => Math.min(3+w,10);
  const factor = n => [0,1,1.5,2,2.5][n];
  const teamHP = (w,n) => Math.round(bosses[w].base*bosses[w].curve*factor(n)/100);
  const phase = s => 1 + bosses[s.wave].tiers.filter(t => s.hp<=t).length;
  const pilots = s => s.players.filter(p=>p.role==="pilot");
  const active = s => pilots(s).filter(p=>["fight","guard","core"].includes(p.state));
  const actor = s => s.stage==="relay" ? s.clear[0] : null;
  const continuing = s => ["passed","skipped"].includes(s.result) && s.wave<15;
  const earned = (s,id) => Object.values(s.tasks).reduce((v,t)=>v+(t.payee===id?t.value:0),0);
  const offer = v => ["无任务","1 艘普通","1 艘精英","2 艘精英"][v];
  // The owner's private field and the combined field refer to the same marked ships.
  const extras = (s,id) => s.tasks[id]?.members.map(k=>s.units[k]).filter(Boolean) || [];
  const cap = 5, startingRescue=30, waveLimit=10;
  const cost = (remainingShips,isBoss=false) => isBoss?waveLimit:Math.min(waveLimit,remainingShips);
  const pool = s => Object.values(s.units).filter(u=>s.leaks.includes(u.from));
  const field = s => s.slots.map(k=>s.units[k]).filter(Boolean);
  const reserve = s => s.waiting.map(k=>s.units[k]);
  const owners = s => [...new Set(pool(s).map(u=>u.from))].sort();
  const remaining = s => pool(s).length;
  const ships = (s,id) => s.counts[id] ?? 0;
  // A room uses one reproducible sample per round. A fresh demo gets a fresh seed.
  const normal=["扫射弹幕艇","裂变冲锋舰","棱盾重巡","焦灼干扰艇","轨迹灼烧手","引力布雷艇","飞梭猎手"];
  const elite=["潮汐布雷官","裁网师","驭弹鹦鹉螺","锁喉钳卫","镜巡使","逆潮司帆","穿星哨戒"];
  function roll(s,n) {
    // Mulberry32 for repeatable offline play examples, including neighboring demo seeds.
    s.seed=(s.seed+0x6d2b79f5)>>>0;
    let x=s.seed;
    x=Math.imul(x^(x>>>15),x|1);
    x^=x+Math.imul(x^(x>>>7),x|61);
    return Math.floor(((x^(x>>>14))>>>0)/4294967296*n);
  }
  function shuffle(s,source) {
    const a=source.slice();
    for (let i=a.length-1;i>0;i--) {
      const j=roll(s,i+1);
      [a[i],a[j]]=[a[j],a[i]];
    }
    return a;
  }
  function contracts(s) {
    const values=shuffle(s,[1,2,3,1+roll(s,3),1+roll(s,3),1+roll(s,3)]);
    const singles=shuffle(s,normal), majors=shuffle(s,elite), pairs=[];
    for (let i=0;i<elite.length;i++) for (let j=i+1;j<elite.length;j++) pairs.push([elite[i],elite[j]]);
    const doubles=shuffle(s,pairs);
    return values.map(value=>{
      const ships=value===1?[singles.pop()]:value===2?[majors.pop()]:doubles.pop();
      return {name:ships.join("、"),enemies:ships,value};
    });
  }
  function openRound(s,kind) {
    const order=shuffle(s,pilots(s).map(p=>p.id));
    const cards=kind==="plugin"?shuffle(s,bosses[s.wave].cards).slice(0,6).map(name=>({name})):contracts(s);
    s.stage="prize";
    s.seconds=10;
    s.draft={kind,order,index:0,cards:cards.map((card,slot)=>({...card,slot,owner:null}))};
    s.rounds.push({kind,order});
  }
  const turn=s=>s.stage==="prize"?s.draft.order[s.draft.index]:null;
  function fallback(s) {
    const open=s.draft.cards.filter(c=>!c.owner);
    if (s.draft.kind==="bounty") open.sort((a,b)=>a.value-b.value || a.slot-b.slot);
    return open[0].slot;
  }
  function choose(s,id,slot,auto=false) {
    const d=s.draft;
    if (turn(s)!==id || !Number.isInteger(slot) || !d.cards[slot] || d.cards[slot].owner) return "";
    const card=d.cards[slot], p=pilots(s).find(x=>x.id===id);
    card.owner=id;
    let line=id+(auto?" 超时自动选":" 选择")+" "+(slot+1)+" 号「"+card.name+"」";
    if (d.kind==="plugin") p.plugin={slot,name:card.name};
    else {
      p.bounty={slot,value:card.value,enemies:card.enemies};
      line+=" · 赏金 +"+card.value+"，未预付";
    }
    d.index++;
    if (d.index<d.order.length) s.seconds=10;
    else if (d.kind==="plugin" && s.wave!==14) {
      openRound(s,"bounty");
      line+=" · 赏金轮重新抽签";
    } else settle(s,"passed");
    return line;
  }
  // Convert guide placeholders to the same explicit seat/round/slot events as manual play.
  function resolve(s,e) {
    if (e.kind==="demoPick") return {kind:"pick",id:turn(s),round:s.draft.kind,slot:e.slot??fallback(s)};
    return e;
  }
  function initial(n=4,wave=7,rescue=startingRescue,picks=[3,1,2,3],seed=Math.floor(Math.random()*4294967296)) {
    const points=Array.isArray(rescue) ? rescue : Array(n).fill(rescue);
    if (![2,3,4].includes(n) || !Number.isInteger(wave) || wave<1 || wave>15 ||
        points.length!==n || points.some(v=>!Number.isInteger(v) || v<1 || v>startingRescue)) throw new RangeError("Invalid scenario");
    const tasks={}, units={};
    const players=Array.from(slots.slice(0,n),(id,i)=>({
      id,role:"pilot",rescue:points[i],state:bosses[wave]?"guard":"fight",
      damage:0,plugin:null,bounty:null,bonus:0,fell:false,assessed:0,spent:0
    }));
    if ([5,9].includes(wave)) {
      players.forEach(({id},i)=>{
        const pick=picks[i];
        const value=pick?.value??pick;
        if (![1,2,3].includes(value)) return;
        const size=value===3 ? 2 : 1;
        const members=Array.from({length:size},(_,j)=>id+"-T"+j);
        const enemies=pick.enemies || (value===1?normal:elite).slice(i,i+size);
        tasks[id]={value,size,members,enemies,payee:null,void:false,engaged:false};
        members.forEach((key,j)=>{units[key]={key,from:id,batch:2,hp:100,marked:true,type:enemies[j]};});
      });
    }
    return {n,wave,players,seed,draft:null,rounds:[],seconds:bosses[wave]?180:120,expired:[],host:"A",epoch:1,roster:n,stage:"own",hp:bosses[wave]?100:null,
      clear:[],leaks:[],counts:{},unresolved:[],slots:[],waiting:[],units,tasks,hadRelay:false,perfect:false,result:null,crew:players.map(p=>p.id),log:[]};
  }
  function settle(s,result) {
    s.stage="done";
    s.result=result;
    s.perfect=s.hadRelay && result==="passed";
    for (const t of Object.values(s.tasks)) if (!t.payee) t.void=true;
    s.units={};
    s.slots=[];
    s.waiting=[];
    s.clear=[];
  }
  // Only owners whose ships still exist on the field or in reserve need rescue.
  function fail(s) {
    if (s.wave===15) return settle(s,"final_lost");
    s.unresolved=bosses[s.wave] ? pilots(s).map(p=>p.id) : owners(s);
    for (const p of pilots(s)) {
      if (!s.unresolved.includes(p.id)) continue;
      p.assessed=cost(ships(s,p.id),!!bosses[s.wave]);
      p.spent=Math.min(p.rescue,p.assessed);
      p.rescue-=p.spent;
      if (p.rescue===0) {
        p.role="choice";
        p.state="out";
      }
    }
    settle(s,pilots(s).length?"skipped":"exhausted");
  }
  function deploy(s) {
    // Proposed tie-break: active remnants first, then unspawned ships. Alternate owners.
    const units=pool(s);
    for (const u of units) u.hp=100; // Exactly once, at initial entry. Never during handover.
    for (const future of [false,true]) {
      const lists=s.leaks.slice().sort().map(id=>units.filter(u=>u.from===id && u.future===future));
      for (let i=0;lists.some(a=>i<a.length);i++) {
        for (const a of lists) if (a[i]) s.waiting.push(a[i].key);
      }
    }
    s.slots=s.waiting.splice(0,cap);
  }
  function relayOrFinish(s) {
    if (active(s).length) return;
    if (!remaining(s)) return settle(s,"passed");
    if (!s.clear.length) return fail(s);
    if (!s.hadRelay) {
      s.seconds=120;
      deploy(s);
    }
    s.hadRelay=true;
    s.stage="relay";
  }
  function transfer(s,e) {
    const sizes=groups[s.wave], t=s.tasks[e.id];
    if (!Number.isInteger(e.batch) || e.batch<0 || e.batch>=sizes.length ||
        (t?.engaged && e.batch!==sizes.length-1) ||
        !Number.isInteger(e.count) || e.count<0 || e.count>sizes[e.batch] ||
        !Number.isInteger(e.hp) || e.hp<1 || e.hp>100) return false;
    for (let i=e.batch;i<sizes.length;i++) {
      const n=i===e.batch?e.count:sizes[i];
      for (let j=0;j<n;j++) {
        const key=e.id+"-"+i+"-"+j;
        const hp=i===e.batch && j===0?e.hp:100;
        s.units[key]={key,from:e.id,batch:i+1,marked:false,hp};
      }
    }
    const own=Object.values(s.units).filter(u=>u.from===e.id);
    for (const u of own) u.future=u.batch>e.batch+1;
    if (own.length) {
      s.leaks.push(e.id);
      s.counts[e.id]=own.length;
    }
    return true;
  }
  function destroy(s,u,who) {
    delete s.units[u.key];
    if (s.stage==="relay") {
      s.counts[u.from]--;
      const i=s.slots.indexOf(u.key);
      s.slots[i]=s.waiting.shift() || null;
    }
    if (!u.marked) return "";
    const t=s.tasks[u.from];
    t.engaged=true;
    if (extras(s,u.from).length) return who+" 击破 "+u.from+" 组第 1 艘 · 尚未结清";
    t.payee=who;
    return who+" 完成 "+u.from+" 组，赏金 +"+t.value+" · 第 "+(s.wave+1)+" 波进港到账";
  }
  function relayAction(s,p,e) {
    if (p.id!==actor(s)) return "";
    if (e.kind==="fall") {
      p.fell=true;
      s.clear.shift();
      return p.id+" 联防阵亡，剩 "+remaining(s)+" 艘 · 本区已肃清，防线未受损";
    }
    const list=field(s).filter(u=>(!e.from || u.from===e.from) && (!e.key || u.key===e.key));
    const u=e.kind==="target" ? list.find(x=>x.marked) : list[0];
    if (!u) return "";
    if (e.kind==="weaken") {
      if (u.hp<=25) return "";
      u.hp=25;
      return p.id+" 将 "+u.from+" 的一艘残敌打至 25%";
    }
    if (!["kill","target","sweep"].includes(e.kind)) return "";
    const count=e.kind==="sweep" ? e.count??list.length : 1;
    if (!Number.isInteger(count) || count<1 || count>list.length) return "";
    const before=s.waiting.length;
    const rewards=[], cleared=[];
    for (const unit of list.slice(0,count)) {
      const msg=destroy(s,unit,p.id);
      if (msg) rewards.push(msg);
      if (ships(s,unit.from)===0) cleared.push(unit.from);
    }
    return p.id+" 联防击毁 "+count+" 艘"+(before?"，补位 "+(before-s.waiting.length)+" 艘":"")+"，余 "+remaining(s)+" 艘"+
      (cleared.length?" · "+cleared.join("、")+" 防区已肃清，防线未受损":"")+
      (rewards.length?" · "+rewards.join(" · "):"");
  }
  function port(s) {
    s.stage="dock";
    s.seconds=90;
    for (const p of pilots(s)) {
      p.state="dock";
      p.funds=pay(s.wave)+p.bonus;
    }
    return s;
  }
  function dock(...args) {return port(initial(...args));}
  function depart(s) {
    s.stage="own";
    s.crew=pilots(s).map(p=>p.id);
    s.seconds=bosses[s.wave]?180:120;
    const left=[];
    for (const p of pilots(s)) {
      p.state=bosses[s.wave]?"guard":"fight";
      if (p.funds) left.push(p.id+" 余 "+p.funds);
      p.funds=0;
    }
    return "按当前装配出击"+(left.length?" · 离港结算 "+left.join("、"):"");
  }
  function outfit(s,p,e) {
    if (e.kind==="spend" && p.state==="dock" && p.funds>0) {
      p.funds--;
      return p.id+" 整备支出 1，剩 "+p.funds;
    }
    if (e.kind==="unready" && p.state==="ready") {
      p.state="dock";
      return p.id+" 取消就绪，倒计时不变";
    }
    if (e.kind!=="ready" || p.state!=="dock") return "";
    p.state="ready";
    if (pilots(s).every(x=>x.state==="ready")) return "全员就绪，提前"+depart(s);
    return p.id+" 已就绪";
  }
  function advance(s) {
    const next=initial(s.n,s.wave+1,startingRescue,s.players.map(p=>p.role==="pilot"?p.bounty:null),s.seed);
    next.host=s.host;
    next.epoch=s.epoch;
    for (const [i,p] of next.players.entries()) {
      p.role=s.players[i].role;
      p.rescue=s.players[i].rescue;
      if (p.role==="pilot") p.bonus=earned(s,p.id);
      else p.state="out";
    }
    next.roster=pilots(next).length;
    next.log=s.log.concat("第 "+next.wave+" 波休整港 · "+next.roster+" 人出击，每人拨款 "+pay(next.wave));
    return port(next);
  }
  // A voluntary departure retires that seat's surviving targets without awarding kills.
  function leave(s,p) {
    if (p.role==="left" || (s.stage==="done" && !continuing(s))) return "";
    const wasPilot=p.role==="pilot", driving=actor(s)===p.id;
    p.role="left";
    p.state="out";
    let line=p.id+" 退出房间";
    if (!pilots(s).length) {
      if (s.host===p.id) s.host=null;
      settle(s,"empty");
      return line+" · 无人继续出击";
    }
    if (s.host===p.id) {
      s.host=pilots(s)[0].id;
      s.epoch++;
      line+=" · "+s.host+" 按入房顺位接任房主";
    }
    if (!wasPilot || s.stage==="done") return line;
    if (s.stage==="prize") {
      const d=s.draft, pos=d.order.indexOf(p.id);
      if (pos>=d.index) {
        d.order.splice(pos,1);
        if (pos===d.index) {
          if (d.index<d.order.length) s.seconds=10;
          else if (d.kind==="plugin" && s.wave!==14) openRound(s,"bounty");
          else settle(s,"passed");
        }
      }
      return line;
    }
    if (s.tasks[p.id] && !s.tasks[p.id].payee) s.tasks[p.id].void=true;
    for (const u of Object.values(s.units)) if (u.from===p.id) delete s.units[u.key];
    s.clear=s.clear.filter(id=>id!==p.id);
    s.leaks=s.leaks.filter(id=>id!==p.id);
    delete s.counts[p.id];
    if (s.stage==="dock") {
      s.roster=pilots(s).length;
      if (pilots(s).every(x=>x.state==="ready")) line+=" · "+depart(s);
    } else if (bosses[s.wave]) {
      if (!active(s).length) fail(s);
      line+=" · 本场首领总耐久不变";
    } else {
      const cancel=s.hadRelay && !remaining(s);
      s.roster=pilots(s).length;
      s.waiting=s.waiting.filter(k=>s.units[k]);
      s.slots=s.slots.map(k=>s.units[k]?k:s.waiting.shift()||null);
      relayOrFinish(s);
      if (cancel) s.perfect=false;
      line+=driving?" · 交还联防操控":" · 撤回该席位未清敌舰";
    }
    return line;
  }
  function observe(s,p,e) {
    if (s.stage==="done" && !continuing(s)) return "";
    if (p.role!=="choice" || e.kind!=="watch") return "";
    p.role="viewer";
    return p.id+" 继续观战，不参与后续出击";
  }
  function deductions(s) {
    return s.players.filter(p=>p.spent).map(p=>p.id+" −"+p.spent+" 点"+(p.rescue===0?"（淘汰）":"")).join("、");
  }
  function elapse(prev,e) {
    if (!["own","relay","dock","prize"].includes(prev.stage) || !Number.isInteger(e.seconds) ||
        e.seconds<=0 || e.seconds>prev.seconds) return prev;
    const s=JSON.parse(JSON.stringify(prev));
    s.seconds-=e.seconds;
    const boss=bosses[s.wave], label={dock:"休整",prize:"选卡",own:boss?"首领战":"个人战场",relay:"联防"}[s.stage];
    let line=label+"经过 "+e.seconds+" 秒，剩 "+s.seconds+" 秒";
    if (s.seconds===0) {
      line=label+"时间到";
      s.expired.push(s.stage);
      if (s.stage==="dock") {
        line+=" · "+depart(s);
      } else if (s.stage==="prize") {
        line=choose(s,turn(s),fallback(s),true);
      } else if (s.stage==="relay") {
        line+=" · 不再换人，按场上与后备结算";
        fail(s);
      } else if (boss) {
        for (const p of active(s)) p.state="timeout";
        line+=s.wave===15?" · 末战失守":" · 跳过首领，无奖励";
        fail(s);
      } else {
        const list=active(s);
        if (!e.snapshots || Object.keys(e.snapshots).length!==list.length) return prev;
        for (const p of list) {
          const sample=e.snapshots[p.id];
          if (!sample || !transfer(s,{...sample,id:p.id})) return prev;
          const count=ships(s,p.id);
          p.state=count?"timeout":"clear";
          if (!count) s.clear.push(p.id);
          line+=" · "+p.id+" 剩 "+count+" 艘";
        }
        relayOrFinish(s);
        if (s.stage==="relay") line+=" · "+actor(s)+" 接手，联防另计 120 秒";
      }
      if (s.unresolved.length) line+=" · 防线强度 "+deductions(s);
    }
    s.log.push(line);
    return s;
  }
  // Idempotence here is per local revision. The network protocol also needs a host epoch.
  function step(prev,e) {
    if (e.rev!==undefined && e.rev!==prev.log.length) return prev;
    if (e.epoch!==undefined && e.epoch!==prev.epoch) return prev;
    if (e.kind==="elapse") return elapse(prev,e);
    if (e.kind==="next") return prev.stage==="done" && continuing(prev) ? advance(prev) : prev;
    const s=JSON.parse(JSON.stringify(prev));
    const p=s.players.find(x=>x.id===e.id);
    if (!p) return prev;
    const who=p.id, boss=bosses[s.wave];
    let line="";
    if (e.kind==="exit") {
      line=leave(s,p);
      if (!line) return prev;
    } else if (p.role!=="pilot") {
      line=observe(s,p,e);
      if (!line) return prev;
    } else if (s.stage==="done") return prev;
    else if (s.stage==="dock") {
      line=outfit(s,p,e);
      if (!line) return prev;
    } else if (s.stage==="prize") {
      if (e.kind!=="pick" || e.round!==s.draft.kind) return prev;
      line=choose(s,who,e.slot);
      if (!line) return prev;
    } else if (s.stage==="relay") {
      line=relayAction(s,p,e);
      if (!line) return prev;
      relayOrFinish(s);
    } else if (boss) {
      if (e.kind==="join" && p.state==="guard") {
        p.state = "core";
        line = who+" 清完护卫，首领剩 "+s.hp+"%";
      } else if (e.kind==="down" && ["core","guard"].includes(p.state)) {
        line = who+(p.state==="guard" ? " 阵亡，其护卫撤退" : " 阵亡，已确认贡献 "+p.damage+"%");
        p.state = "down";
        if (!active(s).length) fail(s);
      } else if (e.kind==="hit" && p.state==="core" && Number.isInteger(e.value) && e.value>0) {
        // Normalized, already admitted across any phase changes. No raw hit/part damage here.
        const delta = Math.min(e.value,s.hp);
        p.damage += delta;
        s.hp -= delta;
        line = who+" 累计削减 "+p.damage+"%，共享剩余 "+s.hp+"%";
        if (!s.hp) {
          for (const x of pilots(s)) if (x.state!=="down") x.state="clear";
          if (s.wave===15) settle(s,"won");
          else openRound(s,"plugin");
        }
      } else return prev;
    } else {
      if (p.state!=="fight") return prev;
      const targets=extras(s,who);
      if (e.kind==="clear") {
        let credit="";
        for (const u of targets) credit=destroy(s,u,who);
        p.state="clear";
        s.clear.push(who);
        line=who+" 清场，顺位 "+s.clear.length+(credit?" · "+credit:"");
      } else if (e.kind==="target" && targets.length) {
        line=destroy(s,targets[0],who);
      } else if (e.kind==="damage" && targets[0]?.hp>25) {
        s.tasks[who].engaged=true;
        targets[0].hp=25;
        line=who+" 将赏金舰打至 25%";
      } else if (e.kind==="down") {
        if (!transfer(s,e)) return prev;
        p.state="down";
        line=who+" 阵亡，遗留 "+ships(s,who)+" 艘";
      } else return prev;
      relayOrFinish(s);
    }
    if (s.stage==="relay" && actor(prev)!==actor(s)) {
      line+=" · "+actor(s)+" 接手 "+owners(s).join("、")+"，场上 "+field(s).length+"，后备 "+s.waiting.length+
        (prev.hadRelay?" · 延续余血":" · 存活敌舰回满");
    }
    if (prev.stage!=="done" && ["exhausted","skipped"].includes(s.result)) {
      line+=" · 防线强度 "+deductions(s);
    }
    s.log.push(line);
    return s;
  }
  const scenarios = [
    {name:"四人接力",n:4,wave:7,events:[
      {id:"A",kind:"down",batch:0,count:1,hp:40},
      {id:"B",kind:"down",batch:1,count:2,hp:100},
      {id:"C",kind:"clear"},{id:"D",kind:"clear"},
      {id:"C",kind:"kill",from:"B"},{id:"C",kind:"weaken",from:"A"},
      {id:"C",kind:"fall"},{id:"D",kind:"kill",from:"A"},{id:"D",kind:"sweep"}]},
    {name:"双人救场",n:2,wave:3,events:[
      {id:"A",kind:"down",batch:0,count:1,hp:40},{id:"B",kind:"clear"},
      {id:"B",kind:"kill"},{id:"B",kind:"sweep"}]},
    {name:"30% + 70%",n:2,wave:4,events:[
      {id:"A",kind:"join"},{id:"A",kind:"hit",value:20},
      {id:"B",kind:"join"},{id:"A",kind:"hit",value:10},
      {id:"B",kind:"hit",value:20},{id:"B",kind:"hit",value:30},
      {id:"B",kind:"hit",value:20},{kind:"demoPick",slot:2},{kind:"demoPick",slot:0},
      {kind:"demoPick",slot:1},{kind:"demoPick",slot:3}]},
    {name:"赏金转手",n:2,wave:5,events:[
      {id:"A",kind:"target"},{id:"A",kind:"damage"},
      {id:"A",kind:"down",batch:1,count:0,hp:100},{id:"B",kind:"clear"},
      {id:"B",kind:"kill"},{kind:"next"}]},
    {name:"按防区结算",n:2,wave:1,events:[
      {id:"A",kind:"down",batch:0,count:1,hp:75},{id:"B",kind:"clear"},{id:"B",kind:"fall"}]},
    {name:"房主淘汰",n:2,wave:7,rescue:[3,30],events:[
      {id:"A",kind:"down",batch:1,count:3,hp:50},{id:"B",kind:"clear"},{id:"B",kind:"fall"},
      {id:"A",kind:"watch"},{kind:"next"},{id:"B",kind:"ready"},{id:"A",kind:"exit"}]},
    {name:"仅 B 防区还有残敌",n:3,wave:7,events:[
      {id:"A",kind:"down",batch:1,count:1,hp:25},{id:"B",kind:"down",batch:1,count:1,hp:40},
      {id:"C",kind:"clear"},{id:"C",kind:"kill",from:"A"},{id:"C",kind:"fall"}]},
    {name:"30 艘联防",n:4,wave:9,picks:[3,3,3,3],events:[
      {id:"A",kind:"down",batch:0,count:4,hp:100},{id:"B",kind:"down",batch:0,count:4,hp:100},
      {id:"C",kind:"down",batch:0,count:4,hp:100},{id:"D",kind:"clear"}]},
    {name:"末战失守",n:2,wave:15,events:[
      {id:"B",kind:"join"},{id:"B",kind:"hit",value:30},{id:"A",kind:"down"},
      {id:"B",kind:"hit",value:50},{id:"B",kind:"down"}]},
    {name:"普通波超时",n:4,wave:7,events:[
      {id:"B",kind:"down",batch:1,count:1,hp:40},{id:"C",kind:"clear"},{id:"D",kind:"clear"},
      {kind:"elapse",seconds:120,snapshots:{A:{batch:1,count:1,hp:25}}},
      {id:"C",kind:"kill",from:"A"},{kind:"elapse",seconds:90},{id:"C",kind:"fall"},
      {kind:"elapse",seconds:30}]},
    {name:"首领超时",n:2,wave:8,events:[
      {id:"B",kind:"join"},{id:"B",kind:"hit",value:50},{kind:"elapse",seconds:120},
      {id:"A",kind:"join"},{id:"A",kind:"hit",value:30},{kind:"elapse",seconds:60}]},
    {name:"休整限时",n:2,wave:1,dock:true,events:[
      {id:"A",kind:"spend"},{id:"A",kind:"ready"},{kind:"elapse",seconds:60},{kind:"elapse",seconds:30}]},
    {name:"六选四",n:4,wave:4,events:[
      {id:"A",kind:"join"},{id:"A",kind:"hit",value:100},
      {kind:"demoPick",slot:3},{kind:"demoPick",slot:0},{kind:"demoPick",slot:5},{kind:"elapse",seconds:10},
      {kind:"demoPick",slot:2},{kind:"demoPick",slot:4},{kind:"elapse",seconds:10},{kind:"demoPick"},
      {kind:"next"}]},
    {name:"四人剩两人",n:4,wave:15,dock:true,events:[
      {id:"A",kind:"exit"},{id:"C",kind:"exit"},{id:"B",kind:"ready"},{id:"D",kind:"ready"},
      {id:"B",kind:"join"},{id:"B",kind:"hit",value:30},{id:"D",kind:"join"},{id:"D",kind:"hit",value:70}]}
  ];
  function ranking(s) {
    if (!bosses[s.wave] || !["done","prize"].includes(s.stage) || s.result==="empty") return [];
    const rows=s.players.filter(p=>s.crew.includes(p.id))
      .map(({id,damage})=>({id,damage})).sort((a,b)=>b.damage-a.damage);
    rows.forEach((p,j)=>{p.rank=j && p.damage===rows[j-1].damage ? rows[j-1].rank : j+1;});
    return rows;
  }
  return {initial,dock,step,ranking,scenarios,groups,names,bosses,pay,factor,teamHP,phase,ships,remaining,
    actor,active,earned,offer,extras,field,reserve,owners,pilots,continuing,cap,startingRescue,cost,deductions,turn,fallback,resolve};
})();
if (typeof module!=="undefined") module.exports = VoyageModel;
