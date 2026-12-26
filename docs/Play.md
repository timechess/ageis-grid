# Aegis Grid · Flight manual 0.9.3

Use a keyboard and mouse. Extract the whole desktop archive before launching.

- Windows x64 — run Aegis Grid.exe.
- Linux x86_64 — run ./AegisGrid.x86_64 in the extracted folder. If the executable bit is lost, run chmod +x AegisGrid.x86_64 first.
- Web — click the game to give it keyboard focus and enable sound. For local play, extract the Web ZIP, start python3 -m http.server 8000 --bind 127.0.0.1 in that folder and open http://127.0.0.1:8000/ in a WebGL 2 browser.

## First flight

The game offers Flight School before your first manual flight. You can skip it and return from the title screen.

In a manual solo voyage, click a difficulty or use the arrow keys or **1–5** and press **Enter**. The score multipliers are ×0.64 on Easy, ×0.81 on Normal, ×1.00 on Hard, ×1.25 on Extreme and ×1.50 on Ace. In manual solo and co-op play, enemy stats scale relative to the same wave on Hard. On Extreme, hull rises from 105% to 150% and damage from 104% to 140%. On Ace, hull rises from 110% to 200% and damage from 108% to 180%. Growth starts slowly and reaches its full value on wave 15. Attack cadence matches Hard. Solo Autopilot offers Easy, Normal and Hard. The first choice defaults to Normal. Later voyages remember your selection. Continuing a save keeps its difficulty.

**Flight School** has seven lessons. During a demo, click a lesson number or press **1–7** to jump straight to it. Press **Enter** to skip the demo or **V** to replay it during practice.

In lesson 2, land five overdrive shots on the moving target. In lesson 3, block three practice rounds with your trail across as many volleys as you need. Try Comet in lessons 4 and 5. Three pieces turn drifts into fire trails. With six, even a dash from a standstill can trigger a burst.

- Retry with **R** and move between lessons with **Page Up / Page Down**. In lessons 4–7, **G** toggles half speed.
- In lesson four, **T** switches between twin trails and Comet flames. It replays a demonstration or restarts your attempt with the new trail. **R** keeps your selection.
- In **Practice**, click a faction or press **Space** to change its rank. Move up or down to choose a faction and left or right to adjust its count. Type a stack count from 0 to 999 and press **Enter** to confirm or **Esc** to cancel. The mouse wheel adjusts stacks in tens. Hold **Shift** for single steps. Honor and Solo do not stack. Press **Enter** to fly. Use **T** for the loadout, **C** to clear statistics and **R** to restart.
- Choose **Start Run** for a 15-wave voyage. Press **U** on the title screen for patch notes.

## Strategies

Choose one of 21 strategies after reviewing the pool in a regular voyage or Autopilot. In solo play you have unlimited time. Browse with the arrows, check factions with **Tab**, then press **Enter** to confirm. You can also click a pennant and confirm the selection with the button below its description.

- **Active strategies** — Click the pennant at the top of the dock, pick any required targets and confirm. Check your order here before launch.
- **Passive strategies** — These trigger automatically. Six strategies change when you first launch with six pieces of their major faction. Drop below six and the combat effect pauses until you have six again.
- **Defense** — Manual voyages, Autopilot and co-op start with 23 to 32 points based on your strategy. The run ends when Defense runs out.
- **Co-op picks** — Pilots pick in random order with 30 seconds per turn. Pass once on your first turn to go to the end of the queue. Each strategy goes to one pilot. A timeout grants an available strategy at random and skips blocked six-piece builds. Pilots can still use the same modules.
- **Clears** — The picker counts clears with each strategy across difficulties, manual voyages, Autopilot and co-op. Pennant frames change at 1, 3 and 5 clears. Your crew sees your chosen pennant with its frame. Frames are cosmetic.

## Special Routes

Open **Special Routes** on the title screen. All three routes support solo play in the browser. Choose with the arrows and **Enter**, click a route or press **1–3**.

### Deep Space

Fly solo without docking. After each wave, take one of three supplies and fly straight into the next fight.

- All three cards come from one pool. You can draw three of the same kind. The first wave offers major factions and combat modules. Each stack reward names one random active faction and shows the gain.
- Stacks and promotions appear in separate drops. Minor promotions unlock after wave **4**, major promotions after wave **8**. Later drops grant more stacks, and bosses award higher-tier combat modules.
- **Esc** opens your loadout. Press it again to return to the same three cards. With all eight slots full, use **1–8** to choose a replacement, **Esc** to cancel the swap, or skip the drop.
- The **Expedition log** shows your best wave on each difficulty and the modules, factions and stacks from each run.
- You have two rescues. After wave 15, end the expedition or stay out and face a boss every fourth wave.

### Autopilot

You choose a strategy and manage purchases, fittings and Ordeals. In flight, the ship adapts to its gear and looks for chances to build stacks when the fight allows.

During a phase change, Autopilot reads each warning and turns, coasts or brakes to avoid the next strike. It keeps steering while the boss is invulnerable. Your speed and remaining fuel affect which gaps the ship can reach.

With advanced Vanguard, Autopilot leads a moving boss, closes under shield and ignites just before contact. After a rebound it can line up a second ram if there’s enough fuel and time. It can also aim for the dragon’s exposed gold segments.

Solo pilots have unlimited time in port. Regular waves last two minutes. Boss waves allow three minutes, including the guards. Esc pauses the fight and the clock.

In both manual and Autopilot solo voyages, your strategy sets your starting Defense. If your ship falls or time runs out, lose one point per surviving enemy, including reserves, or ten for a boss wave. On wave 15, each point buys one extra second after the countdown. If your ship falls and you still have Defense after the loss, return to port for another attempt.

Solo clears unlock Endless for that run and appear in the Autopilot **Run Log**. For a LAN crew of 2–4 on desktop, everyone enters through Autopilot.

### Ace Trials

Take a stock ship through seven bosses in random order. Each appears once per round. Armor never regenerates. Shields recover as usual. Fuel, heat, overdrive and cooldowns carry over between fights.

After each victory, face the next boss or save and return to the title. You can also press **Esc** to save during a fight. You resume at the start of that fight with your streak and the ship you brought into it.

Open the **Trial log** to review the bosses you fought each round and the armor lost in each fight.

Each win adds 10% of base damage to subsequent bosses. Each full round of seven wins adds 30% of base hull. Both bonuses carry over between rounds. Your ship stays the same. After a loss, use **Practice this boss** to retry with the same boss damage and hull. Practice stays off your record.

## Settings

Open **Settings** on the title screen or pause menu. On the first launch, Chinese systems use Simplified Chinese. Other systems use English. The first row switches languages. Move with **Tab** or up and down. Adjust with left and right. Press **Enter** to select. Choose **Apply** to save. **Cancel** or **Esc** discards your changes.

- Desktop builds offer fullscreen and 16:9 window sizes. The browser fits the game to the page or switches to fullscreen when you apply the setting. Reduced motion disables hit shake and softens speed lines, distortion and hit pauses. Combat still includes fast motion and bright flashes.
- **Graphics** defaults to **Full detail**. If heavy firefights slow the game down, try **Performance**. It simplifies backgrounds, exhaust trails and impact sparks while preserving attack warnings, hitboxes and combat timing. It also applies when spectating. You can use it with reduced motion.
- **Defaults** keeps your language, difficulty and tutorial progress.
- Drag the Master, Music and Effects sliders to hear the mix. Click Master or press **M** to toggle all audio. Click Music or press **B** to mute just the score and keep sound effects. Both shortcuts can be rebound.
- The title screen, archives and dock each have their own music. The full main theme plays in the bestiary and records. The three regular battle tracks enter at waves 1, 9 and 13. Each of the seven bosses has a dedicated score that changes with its phases.
- Select an action on the right and press a new key. **Esc** stops listening. Thrust, dash, fire and overdrive also accept the left, middle, right and two side mouse buttons. Shop and audio actions use letters. The panel flags reserved or duplicate keys. Aim, pause, menu and lesson commands stay fixed.
- **Defaults** keeps the language you selected. Use **Apply** to save the reset. This manual uses the default bindings. Follow the in-game prompts after rebinding.

## Co-op voyage (Windows and Linux, 2–4 pilots)

The desktop download includes the WebRTC library. Hosting starts a temporary connection service inside the game. You can leave squad.cfg.example alone. AegisSignal is a separate developer tool.

Play with friends on a trusted LAN. Lobbies have no password. Anyone who can reach the host’s port can request a seat until launch, so check the roster before you start. Avoid public Wi-Fi and do not forward the port to the internet.

1. Use matching desktop builds on the same LAN. In **Co-op voyage**, enter your callsign and select **Open to LAN**. Leave the host port blank to let the game pick one, or enter a free port from 1024 to 65535.
2. Friends can select **Join** beside the host's callsign under **LAN games**. If the game doesn't appear, ask the host to select **Copy IP and port**. Paste the address (e.g. `192.168.1.20:51620`) in the IP field and select **Join by IP**. The captain starts once everyone is ready. The captain selects Hard, Extreme or Ace in the lobby. The LAN list shows the current difficulty. Everyone must ready up again after a change. Autopilot co-op stays on Hard.
3. [Choose your strategies](#strategies) in turn, then dock. Ports last 90 seconds. Ready up to fly early. A red glow marks the last ten seconds. The shop locks for the final second. Finish purchases, loadout changes, strategy orders and ready votes before then. Clear your lane in 120 seconds. In every batch, ships fly in one by one from the gold arrows at the edges, including bounty targets and boss guards. You can hit them once they arrive. Watch the edges even if you destroy the first ship immediately. A downed or timed-out pilot watches the crew take on the remaining ships, including future groups. Cleared pilots take turns in finish order, sharing another 120 seconds. Gold chevrons mark where each incoming ship will enter. Up to eight ships can engage or approach at once. Reserves fly in one by one as slots open. Enemies heal only at the start of joint defense. A handoff preserves damage, incoming ships and the remaining time. **You cannot gain faction stacks during joint defense.** Existing stacks stay active and stacking modules keep their remaining triggers, even when another pilot takes over.
4. Each pilot starts with the Defense of their chosen strategy. Each ship left after joint defense costs its original pilot one point, up to ten per wave. Defense appears below each pennant. When the wave ends, the number flashes red and shows the actual loss. At zero, watch or leave. While active, **Esc** opens your ship loadout while the clock runs. Confirming **Leave room** forfeits your unfinished lane and bounty. You cannot rejoin that voyage. If the captain leaves, command passes to the next active pilot in join order.
5. Waves 4, 8, 14 and 15 share boss health. Damage to matching boss parts carries across lanes. If a teammate breaks a dragon segment or a mirror image, it disappears for everyone. The three-minute timer includes the guards. Attack as soon as your lane opens. Standings show how much of the boss’s starting health each pilot removed. Equal damage earns the same rank. Losing an early boss costs ten points per pilot and skips its reward. The crew pools its remaining Defense for the final fight. Each point buys one extra second once the timer runs out. In both manual and Autopilot co-op, losing the last ship or running out of extra time ends the voyage in defeat.
6. Draft one of six modules after each of the first three boss victories. Waves 4 and 8 also offer six bounty groups. Each round rolls a fresh order. Module cards show faction badges. Click a card or press **1–6** to inspect its effects or a bounty group’s abilities. Select the same card again to confirm. The game picks for you after ten seconds. Your bounty joins the next wave’s second group. The last kill earns the whole reward at port 6 or 10.

**Crew comms** are available from the lobby through the final standings, including while spectating. Tap **T** and click a sticker or use the arrow keys and **Enter**. You can also hold **T**, point and release to send. **Esc** cancels.

Co-op leaves solo saves intact. Scoring, Ordeals and Endless are solo features.

Joint defense switches to a live view of the defender, rendered on your device. The upper right shows active, inbound and reserve ships. Only spectators with ships left in their own lane see a personal count and the Defense at risk. Both lines disappear once that lane is clear. If eliminated, choose Spectate and select a pennant to switch pilots in battle or at port. Purchases and equipment changes update the shelf, cargo and mounts together. You can see triple offers and the chosen module. Click a module to inspect its effects without affecting the pilot. The list updates when the captain changes. For direct joins, use the new captain’s address. Once underway, the crew can pause for up to 30 seconds to reconnect. Restarting the game ends your connection to the run.

Direct joins also work on networks that block multicast. If the host has multiple network interfaces, use the address your crew can reach. All interfaces use the same port. The address 127.0.0.1 only works on the host machine. If the port is busy, clear the field and try again. Launch removes the game from the list and locks the crew.

## Solo saves and reference

In a solo voyage or solo Autopilot run, the large **Combat stacks** number shows what you actually gained during the fight, after caps. Launch bonuses appear separately. The list on the right shows gains by faction. Click **By module** or press **Tab** to see which modules contributed when that breakdown is available. On waves 1–14, the panel flags gains lost on defeat. A wave 15 defeat omits the stack panel.

After a win, press **Enter** to take the highlighted action on the right, such as returning to the dock or collecting a reward. Use the arrow keys to select **Save & Exit to Title** on the left. In co-op, the waiting screen, wave result and boss standings show your own gains. A final defeat shows the reason and damage standings only. The faction and module columns break down the same total. Joint defense adds no stacks.

At port, open **Battle report** above the cargo hold to review these figures until you launch again or leave the voyage.

Solo voyages, Deep Space and solo Autopilot save separately. The game saves your dock decisions, launch and results. Leaving a fight restarts the wave with the same formation and loadout. Resuming after a breach never charges Defense twice. Starting a new run asks before replacing your save on that route.

Leaving a supply drop preserves the same three cards. Ace Trials keeps a separate checkpoint for the current boss. Encounters count toward the same enemy archive across routes.

- **Run Log** records your strategy, bosses, gear, cargo, stacks, Ordeals and wave scores at your first clear of wave 15 in each run. **Tab** switches to Endless results when available. Use the arrows and Page Up / Page Down to browse.
- Co-op clears show each pilot’s strategy, remaining Defense and damage against the final boss. Pilots still in the room share the clear. Endless does not count as a second clear.
- **Modules** lists 148 modules and 18 factions. **Tab** cycles through factions, modules and the glossary. Filter by faction and page through results with the wheel or arrows. New Colors shows 13 possible badges before the exclusions for your current run.
- **Enemies** shows silhouettes until you meet each ship. You do not have to win. Use **1**, **2**, **3** or **Tab** for standard ships, elites and bosses. Use the arrows or wheel to browse. **Space** switches between maneuver diagrams and class comparisons, or between skill pages for a boss. Cyan arrows mark flight paths. Gold reticles mark targets. Select a bar in the comparison to view that ship.
- To back up a desktop save, close the game and copy `settings.cfg` and all files starting with `voyage-`, `survival-`, `auto-` and `rush-` from your save directory.

- Windows — %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
- Linux — ~/.local/share/godot/app_userdata/星轨协议 · 试玩版 by default. A custom XDG_DATA_HOME replaces ~/.local/share.
- Web — progress stays in this browser and site. Clearing site data, private browsing or blocked storage can prevent recovery. Browser and desktop saves are separate.

## Flying and fighting

The blue ring marks the 52-pixel hit radius even when shields are down. Shielded dash rams with Vanguard active retain their 58-pixel reach.

- Move the **mouse** to turn the ship. Hold **W** for thrust. Release it to coast while aiming in another direction. The green arrow shows your velocity. The round reticle follows the gun. Fly outward near a wrap edge to emerge on the opposite side. Blue arcs mark the crossing. Inward gold arrows mark a bouncing edge.
- Hold the **left mouse button** to fire. Aim at the cyan lead marker for moving targets. The left arc and gun vents turn red as heat rises. Two red muzzle marks mean the gun is cooling. The cyan arc tracks shield. Red wingtips and four ticks mark an unshielded ship.
- The screen edge flashes blue on shield hits and red on armor hits. Armor hits shake harder. Hit shakes are spaced at least 0.7 seconds apart. With Redline, the edges glow red as heat builds. Press **Esc** to inspect modules and faction stacks. Each stacking module shows its trigger count and limit. Select it to see how many stacks it has earned. Solo combat pauses. Ace Trials has a pause menu only.
- Press **Shift** to dash or hold it to boost. The five bars on the right show fuel. A red warning means you need more. At 300 speed or more, dash into a turn. Rotate your aim by at least 30° and change course by at least 24° within 0.2 seconds. Your wings charge for 0.1 seconds before releasing a normal drift with a blue arc. Keep turning to try for a perfect drift. You don’t need to dash again.
- For a **Perfect Drift**, enter at 400 speed or more, turn your aim by at least 70 degrees in 0.2 seconds and change your actual course by at least 24 degrees. Meet those conditions right away or during the charge and your gold wings open immediately. You recover 8 fuel and your next shot or ram within 1.5 seconds deals 25% more damage.
- Each drift counts once and lasts 0.6 seconds from release. The twin wing trails cover the path you flew while charging, but only start blocking shots on release. Comet’s drift jets fire from your position at release.
- Graze bullets above 260 speed for fuel and energy. A trail spends durability to intercept ordinary bullets. Beams, blast zones and wave rings pass through.
- You can fire as enemies arrive. Rounds still in flight can hit once entry protection ends. In regular solo campaign waves, destroying the last ship in a group while alive clears enemy fire.
- **Space** triggers overdrive. Hits, drifts and grazes refill energy. Overheating prevents activation, even if you can still fire.
- **Rangefinder** grants Focus stacks every 3 consecutive gun hits on the same ship. A miss or a hit on another ship resets the count. **Far Lens** lets each shot curve toward one ship ahead. Neither requires a minimum range.
- **Chime Pair** checks distance when a main shot hits a hull. If the module is ready and your shields are below maximum, it restores shields within 220 pixels of the hull edge, measured from your ship's center. No mark or minimum speed is required.
- **Half Moon** counts gun hits while you still have shields at impact. At zero shields the count pauses and you keep your progress. Once Prism is active, **Moonwell** boosts Prism damage even at zero shields.

### Flight mechanics

- When a hit breaks the shield, half the overflow reaches armor. A ship with no shield takes full damage. Passing from one formation to the next grants no automatic repair or fuel.
- With three Ember modules, ignition costs no fuel during Overdrive, even with an empty tank. Holding boost still drains fuel. The ignition cooldown stays the same.
- Outside this effect, ignition can borrow up to 5 fuel. Regeneration waits the usual 0.5 seconds and repays the debt before filling the gauge.
- **Comet** can fight at range. With Comet Clip, gun hits splash for 4 seconds after a wrap, even if your trail never touches an enemy. For close combat, pair Loop Gate with Arc Lance. Land a shielded ram within 2 seconds of wrapping to build both Comet and Vanguard stacks.
- With Comet, drifts restore 5 fuel, or 13 in total for a perfect drift. Three burns on one ship in two seconds trigger a burst for 240% trail damage. Nearby ships take half.
- Volley and the drift engine fire side shots for 40% of gun damage at launch. Critical hits and Prism damage on impact do not increase that amount.
- A shielded Vanguard dash ram protects the ship for 0.4 seconds, including repeat hits. A precise ram clears ordinary shots in the forward semicircle within 120 pixels. Fuel recovery on a precise ram requires a module.

### Build around a maneuver

**Redline** raises gun damage and fire rate as heat builds. Each shot adds 4 heat, except during overdrive or when a shot is heat-free. Gold wing edges mark peak power at 75% heat. Cold Fuse lowers that threshold to 50% or 30% at elite rank. Overdrive holds the current heat level, so you can stay in Overload.

At full heat the gun locks for 3.1 seconds. **Frost Clip** shortens that cooldown by 30% or 50% at elite rank. With advanced Redline, keep holding fire to spend 5 shield per second, then armor down to 1. Firing through overheat resets shield recovery and blocks overdrive. Release the trigger to stop paying and start the cooldown.

**Chronos** earns 3 energy per gun hit outside overdrive. Full energy gives 8 seconds. At the higher rank, start at 25 energy or more for a proportional duration. Press **Space** again to bank the rest. After depletion, spend 10 shield or armor per second for up to 3 more seconds. Shield pays first. You keep at least 1 armor. Each extension pauses shield recovery for 1 second.

**Vanguard** lets you chain rams while shielded. A dash ram restores **3%** of maximum shields. Land a precision ram within 0.15 seconds of ignition for **5%** instead. Both share a 0.8-second cooldown. After a rebound, aim, release **Shift** and press it again within 0.6 seconds. The gold arc closes toward your aim. A press during the first 0.13 seconds stores that heading until the kickback ends. Ignition follows the same fuel rules, cancels sideways drift and launches at full speed. Hit again to repeat, even against the same target. The chain counts up to five. Holding the first boost will not retrigger it.

## The voyage

Clear the wave to win. The right side of the dock lists each group in arrival order. Hover over a familiar ship for its health, damage and a counter. Each run draws four different bosses from seven for waves **4, 8, 14 and 15**. Clear the escorts first. In the final battle, Afterstars marks three points on your route half a second apart. The boss attacks each mark about a second later.

After each of the first three bosses, choose one of three free modules at tier **3, 5 or 6**, respectively. Active factions get priority. Click a display to inspect its dossier. Use the button below to claim it, or press left or right and **Enter**. If your hold is full, free space before the next launch. A third copy can still trigger Discovery.

Each reward carries an **Ordeal**. Reforge raises enemy durability. Frenzy raises enemy damage. Plating reduces damage until you expose the target. The effect starts on the next wave, stacks multiplicatively and carries through bosses and Endless.

The first wave scores 64 on Easy, 81 on Normal, 100 on Hard, 125 on Extreme and 150 on Ace. Multiply the wave’s base score by the difficulty and Ordeal multipliers, then round once per wave. Flight chains are rated separately. Ordeal ranks I, II and III grant 1, 2 or 3 temporary credits and multiply future scores by 1.05, 1.10 or 1.15. Temporary credits are spent first at the next dock.

## Dock

Press **Tab** on the opening pool screen to see exclusions and **Enter** to pick a strategy. Three major and four minor factions are restricted each run. Honor and Solo are exempt from the draw. A module with a major badge is filtered by that badge. A minor-only module leaves the pool if all its badges are restricted. Modules still in the pool keep every badge.

- Eight slots flank the ship. Cargo and the shop sit below it. Hover over an offer or select a fitted module to compare its full standard and elite effects. Click the offer again to buy. Right-click or choose **Details** for notes and the glossary. **R** rerolls. **F** freezes unsold stock for the next dock or thaws it. The shop can level once per visit. Tiers 3 and 5 add shelf space.
- Income rises from 4 to 10. A reroll normally costs 1. Ordinary gear costs 2 to 4 and consumables cost 1 to 4. Sell standard gear for 1 and elites for 3. Ballast pays first, then Drydock. Unspent credits expire on launch.
- Count the marks along the top of the icon frame to read the tier. A tinted offer shows its major faction. Other offers keep the dark shop background.
- A gold sweep marks an offer only if you have a standard copy of an eligible model fitted or stored. An elite alone does not light it up. Three gold diamonds mean a purchase will merge three copies into one elite and offer a **Discovery**. A gold outline marks elite modules in fitted slots and cargo. The shelf rail turns ice blue when frozen.
- In **Discovery**, click a reward to take it, or use **←** or **→** to highlight an item and **Enter** to confirm. The lower right shows where the new elite is fitted or stored.
- **Full cargo** flashes red for unclaimed Discovery and boss rewards. The dock lists the waiting modules and shows how many you will forfeit. Fit or sell a module to receive the next reward automatically. An immediate triple can merge even with a full hold. Unclaimed Recast and New Colors tokens carry over to the next dock. Other unclaimed rewards expire at launch.
- In the title screen catalog, open **Modules**, press **F** and select a faction. Results run from the lowest tier to the highest. **Show all** clears the filter.
- Drag from cargo to a slot or swap with the item inside it. Any module fits any of the eight slots. Weapon, Engine, Shield and Core each have two. A partner is the active module in the other slot of the same pair. Position matters when an effect specifies it.
- Click a faction on the left to view the current run's pool by tier. Dim rows require higher shop tiers. Gold stars mark owned models. Click an entry to inspect, and press **Esc** to back out one level.
- Distinct models count toward factions. Majors activate at 3 and advance at 6. Fitted Honor modules add one to every major's count, once per ship. Only real badges, including transferred ones, determine membership, partner conditions and stack targets.
- Named rewards can bank stacks before activation. Effects that specify active factions check them when triggered. Removing a badge preserves stacks. Fortune, Dividend and Research also count in cargo.
- When several factions gain stacks from the same effect, they all use the Research bonus from before that effect. Lost Ticket counts free rerolls used at this dock without spending unused ones.
- Free rerolls stack and carry over to later docks. The reroll button shows the remaining count. Dock-only rerolls are spent first and expire on departure.
- Only one copy of a passive works. Fitted copies take priority, then elite grade, then earlier slots. Instant items resolve individually. Pickups trigger on each acquisition. A triple triggers the elite pickup once. Moving gear and refitting do not trigger pickups.
- Fit Echo Plate alongside Star Gauge to repeat the pickup at each arrival. Duet repeats a partner’s successful launch stack effect. Shunt raises a partner’s combat stack limit. You still have to perform the action.
- Each additional stack gives the same base gain. Probabilities, extra shots and trigger counts retain their own caps. Each faction can hold 999 stacks. Click Etch for damage at the current mark limit. Last Lens raises the cap from 10 to 14 (16 elite) and increases damage taken per mark.
- Solo waves allow two minutes, or three for bosses. Defeat or timeout costs one Defense per surviving enemy or ten for a boss wave. If Defense remains, advance to the next dock without a clear reward. On wave 15, each point buys one extra second. If you lose your ship with Defense to spare, regroup at the same dock.

With **Crosslink**, pair Brass Rivet with Tenth Mark in a different mount. When Volley and Ember are both active, each gains 5 stacks on launch. Fit Duet beside Brass Rivet to repeat that gain. Replace growth modules before the final boss while keeping the factions you need active.

### Special orders

Instant effects resolve on purchase. Cargo modules work straight from the hold. Orders remember their target between docks. Select it again to cancel. Refitting can pause an order until its target is active again.

- **Star Chart** draws up to two models from the current shop pool, including lower tiers and instant modules. Pick one to stock at a discount of 1 credit. You still need to buy it.
- **Pilot Pass** works from cargo. It saves 1 credit on each of your first two eligible purchases per dock, or 2 credits each at elite. Other discounts apply first. An item already at the 1-credit minimum leaves both uses intact.
- **Nameplate** adds 2 credits to the first sale of a different Vanguard model per dock. **Return Slip** adds 1 credit to your first sale of any other model. Both work from cargo and can apply to the same sale. Elite versions cover two sales each.
- **Consumables with an elite effect can merge.** Second Look and Cradle each form triples. Star Chart, Relic Hunt, Recast and New Colors do not.
- **Recast** and **New Colors** stay in cargo until you use them. Purchases are paid for once. Strategy rewards are free. Choose a target when you use the token. Cancel to keep it. Recast copies a standard module from your ship or cargo without its extra badges. The copy can complete a triple. Strategy 16 grants Recast at docks 5 and 10.
- **Relic Hunt** immediately rerolls the shop when purchased, favoring the active faction you choose. **Joint Order** gives your chosen minor faction stacks on three paid rerolls per dock.
- **Cradle** replaces standard cargo with a random module from the same faction one tier higher. At elite, choose between two. **Second Look** survives its own triple. It is consumed when a different model merges and lets you take two Discovery rewards, or all three at elite.
- **New Colors** can appear in a tier 6 shop or as a wave 14 reward. Strategy 12 grants one at docks 4, 8 and 12. It grants one eligible faction, excluding Solo, Honor, Fortune, Research and Dividend. Pick a fitted module without that badge. Confirm to add it. The badge survives moves and triples but leaves with a sold or replaced module. This item is excluded from Discovery rewards.

### What to look for in flight

- **Moonwell** uses maximum shields. Its full bonus applies even if the shield is empty.
- **Everflame** keeps a spent Comet jet burning. The thin flame can still damage ships and trigger bursts. Shots pass straight through it.
- **Star Lance** fires a piercing laser every five main gun shots. Active Focus and Volley stacks both power the beam. Side shots do not count. A beam fired during entry protection misses.
- **Blackout** clears hostile rounds and stuns enemies on a shield break caused by an enemy. It has a 30s cooldown and leaves area hazards in place.
- **Sun Arrow** sends a piercing reflection along the original path 0.4s after a shot fired with shields connects.
- **Fifth Line** pierces on the second direct hit against the same hull within 3 seconds. For 3.5 seconds each shot can also hit the first ship behind its target. Missing or switching targets does not erase the first hit.
- **Parallax** goes in a weapon slot. Hit a hull with the main gun and move 35° around it within 4 seconds. Keep firing for crossfire from your original direction for 3 seconds.
- **Full Draw** delays 50% of damage during overdrive, or 75% at elite. When overdrive ends, each Coolant stack reduces the combined payment by 0.5 damage, or 0.75 at elite.
- **Near Miss** grants an outer shield for 3 seconds on a graze or block. This absorbs damage first.
- **Star Pulse** stores one star every 0.8 seconds of fire, up to three. Release for 0.2 seconds to fire for 1 second per star.
- **Annealer** needs 75% heat. Stop firing and cool naturally to 45%. Fire again within 4 seconds of the muzzle closing for a piercing beam lasting up to 3 seconds. Releasing stops the beam while its timer continues.
- **Transcribe** triggers four extra ticks (six elite) when a gun hit leaves at least ten marks on a hull. All marks stay in place.
- **Comet Line** bends the bright ridge of a drift trail toward a surviving hull you hit directly. Hit another target to redirect the section still on its way.

## Endless

Wave 15 completes the main run. Save and return to the title or make a final refit with the gear you own. Current resources carry over, capped by the new limits. Launching into Endless locks the build. There are no shops or rescues. Ordinary stacking effects stop. Cooling, shield regeneration and combat effects continue.

Waves start at 1. A random boss arrives every fourth wave and can call reinforcements. Bosses can repeat. Only bosses score. Their escorts retreat on defeat. Pick an Ordeal without gear or credits. Ranks I, II and III raise enemy damage by 5%, 9% or 13%, add 5, 10 or 15 stacks to each eligible active faction and multiply future scores by 1.05, 1.10 or 1.15. Each boss also raises base enemy durability and damage. Losing the ship ends the run.

## Elites

- **Pincer** charges after its two tracks cross. Leave the lane before it closes.
- **Mirror Warden** sets up two mirrors. Smash one to cancel its ray. Destroy both to stagger the ship.
- **Tide Sail** alternates expanding and contracting rings with curved volleys. Follow the gaps.
- **Star Sniper** predicts your path and fires three rays. It is briefly exposed after the first.
- **Echo Keeper** protects allies with buoys. Break the buoy to expose the protected hull.

## Boss counters

Watch the boss bar for the phase, move and windup. Dashed warnings become solid when live. Counters briefly stagger a boss. A phase change clears marks on the old shell but preserves faction stacks. Keep your entire shield inside cyan shelters. Cross paths marked with arrows at a right angle. A luminous wake is safe once its leading edge passes.

You can steer through the transition. Several attacks can land during the four beats leading into phase II or the six leading into phase III. Each hit deals twice the boss’s current base damage. The countdown tracks the next attack. Gold means danger, cyan means you are clear of that attack. A cyan arrow points to shelter when available. Muting music does not change the timing.

### Sunray

Sunray leaves the screen to turn between four passes, one per beat. Dodge across the golden arrows. The fourth pass is wider. After a dive, cross the gold ring above 260 speed to stagger the boss. In phase two, watch for delayed dives and returning feathers. After it sees you wrap, it may lunge at the exit.

### Lantern Jelly

Stay in the cyan band between pressure zones. From beat one, fly through a bubble to gain 12 fuel and carry protection outside the band. Gold eyes follow the real body when it swaps places. Decoys can fire. Look for gold points on both sides of a filament and destroy the bead to cut the line. Break two decoys or two beads within one move to interrupt. Tentacle curtains arrive from opposite directions. Shift sideways to line up with the second opening.

### Ouroboros

Ten segments form five pairs that protect the head. Each pair has a gold weak point. Break one segment to remove its partner. The gaps rotate with the cage. Escape when the core lights. During transition, take cover in either cyan scale. Before phase III, dodge one burning scale for every surviving pair of joints. In phase three both fire lines share a cyan gap. Broken segments give you more room.

### Midnight Clock

Closing Hands sweeps inward before the toll at 2.13s. Midnight Eclipse lights five pairs of hour marks before the dial flares at 3.20s. Stay between the cyan lines and away from the hub.

When reversing star shots gain cyan rings, dash through one to turn back its group, recover 18 shield and 12 fuel and expose the core. You can do this once per cast. Beware the inner pulse and the sweeping second hand.

Your recent path can replay in reverse. The echo breaks at wraps. Watch for short cuts along the dashed line. Shoot the gold diamond pendulum to break tracking. During the twelve chimes, the purple bar shows delayed damage. Break a tower to cancel its beam and settle part of the damage. Break both to settle the rest, end the chimes and release the bouncing boundary.

### Forge Crab

Break a claw to open that side of the closing gate. Destroy both to stagger the boss. Escape each rotating hammer face by the shortest route. Counter Iron Waltz near the vents. Moving press plates can hit before they close. Enter the horizontal cyan lane first. In phase III, turn into a vertical lane for the second press.

### Star Lyre

Lit pins mark which strings will cut across your path. Each pluck marks a live beam. Break a pin early to mute its string and cancel its beam. Break two in one round to stop the performance. Listen for the falling notes as the arpeggio sweeps back. Inversion sweeps in, then out from a new center. Dodge the individual notes during a phase change. For the last chord stay between four strings in phase II, or inside a cell of the crossed strings in phase III.

### Mirror Moth

The body and ice-blue reflection take turns diving. The path between them deals damage when they swap. Shatter the reflection to interrupt. Shard Rain cuts in from both sides. Dodge the turning wings at the phase change. A single fold splits open in phase II. In phase III, two folds send six cracks out from the center.

## License and source

Aegis Grid is distributed under the GNU General Public License version 3 only (GPL-3.0-only). See LICENSE.txt. Download the corresponding source from the same release page as the game.

The Godot engine is distributed under the MIT license. See GODOT_LICENSE.txt and GODOT_COPYRIGHT.txt for engine and third-party notices. Flight Lab CN is a renamed subset of Source Han Sans CN Medium. See OFL.txt for the SIL Open Font License.
