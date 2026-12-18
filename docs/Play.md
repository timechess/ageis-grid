# Aegis Grid · Flight manual 0.8.0

Use a keyboard and mouse. Extract the whole desktop archive before launching.

- Windows x64 — run Aegis Grid.exe.
- Linux x86_64 — run ./AegisGrid.x86_64 in the extracted folder. If the executable bit is lost, run chmod +x AegisGrid.x86_64 first.
- Web — click the game to give it keyboard focus and enable sound. For local play, extract the Web ZIP, start python3 -m http.server 8000 --bind 127.0.0.1 in that folder and open http://127.0.0.1:8000/ in a WebGL 2 browser.

## First flight

**Flight School** covers basic flight, perfect drifts, trail bursts and chain rams. During a demo, click a lesson number or press **1–7** to jump straight to it. Watch the key display during a demonstration. Press **Enter** to skip it or **V** to watch it again during practice.

- Retry with **R** and move between lessons with **Page Up / Page Down**. In lessons 4–7, **G** toggles half speed.
- In lesson four, **T** switches between twin trails and Comet flames. It replays a demonstration or restarts your attempt with the new trail. **R** keeps your selection.
- In **Practice**, click a faction or press **Space** to change its rank. Move up or down to choose a faction and left or right to adjust its count. Type a stack count from 0 to 999 and press **Enter** to confirm or **Esc** to cancel. The mouse wheel adjusts stacks in tens. Hold **Shift** for single steps. Honor and Solo do not stack. Press **Enter** to fly. Use **T** for the loadout, **C** to clear statistics and **R** to restart.
- Choose **Start Run** for a 15-wave voyage. Press **U** on the title screen for patch notes and switch versions with the arrow keys.

## Settings

Open **Settings** on the title screen or pause menu. On the first launch, Chinese systems use Simplified Chinese. Other systems use English. The first row switches languages. Move with **Tab** or up and down. Adjust with left and right. Press **Enter** to select. Choose **Apply** to save. **Cancel** or **Esc** discards your changes.

- Desktop builds offer fullscreen and 16:9 window sizes. The browser fits the game to the page or switches to fullscreen when you apply the setting. Reduced motion disables hit shake and softens speed lines, distortion and hit pauses. Combat still includes fast motion and bright flashes.
- Drag the Master, Music and Effects sliders to hear the mix. Click Master or press **M** to toggle all audio. Click Music or press **B** to mute just the score and keep sound effects. Both shortcuts can be rebound.
- Select an action on the right and press a new key. **Esc** stops listening. Thrust, dash, fire and overdrive also accept the left, middle, right and two side mouse buttons. Shop and audio actions use letters. The panel flags reserved or duplicate keys. Aim, pause, menu and lesson commands stay fixed.
- **Defaults** keeps the language you selected. Use **Apply** to save the reset. This manual uses the default bindings. Follow the in-game prompts after rebinding.

## Saving and reference

The game saves your pool, dock decisions, launch, results and Ordeals. You can save and return to the title from pause or close the window. Choose **Continue** next time. Leaving a fight restarts that wave with its original formation, loadout, rescues and previous score. If you lost, you still have to decide on a rescue. Starting a new run asks before replacing the active one.

- **Run Log** records the bosses, gear, cargo, stacks, Ordeals and wave scores at your first clear of wave 15 in each run. **Tab** switches to Endless results when available. Use the arrows and Page Up / Page Down to browse.
- **Modules** lists 121 modules and 18 factions. **Tab** switches lists. Filter by faction and page through results with the wheel or arrows. New Colors shows 13 possible badges before the exclusions for your current run.
- **Enemies** shows silhouettes until you meet each ship. You do not have to win. Use **1**, **2**, **3** or **Tab** for standard ships, elites and bosses. Use the arrows or wheel to browse and **Space** for boss skills.
- With no 0.8.0 save, the game checks for 0.7.1 files first, then 0.7.0 if those are absent. It saves new progress separately. To back up a desktop save, close the game and copy settings.cfg and the voyage- files from your save directory.

- Windows — %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
- Linux — ~/.local/share/godot/app_userdata/星轨协议 · 试玩版 by default. A custom XDG_DATA_HOME replaces ~/.local/share.
- Web — progress stays in this browser and site. Clearing site data, private browsing or blocked storage can prevent recovery. Browser and desktop saves are separate.

## Flying and fighting

- Move the **mouse** to turn the ship. Hold **W** for thrust. Release it to coast while aiming in another direction. The green arrow shows your velocity. The round reticle follows the gun. Crossing a wrap edge locks your heading until half the ship emerges on the opposite side. Stopping or reversing releases it. Inward gold arrows mark a bouncing edge.
- Hold the **left mouse button** to fire. Aim at the cyan lead marker for moving targets. The left arc and gun vents turn red as heat rises. Two red muzzle marks mean the gun is cooling. The cyan arc tracks shield. Red wingtips and four ticks mark an unshielded ship.
- The screen edge flashes blue on shield hits and red on armor hits. Armor hits shake harder. Hit shakes are spaced at least 0.7 seconds apart. Redline overload adds a dim red glow at the sides. Press **Esc** for a pause and enemy tips. Switching windows pauses combat.
- Press **Shift** to dash or hold it to boost. The five bars on the right show fuel. A red warning means you need more. At 300 speed, turn sharply and ignite to drift. A regular drift leaves a cool arc.
- For a **Perfect Drift**, enter at 400 speed or more, turn your aim by at least 70 degrees in 0.2 seconds and change your actual course by at least 24 degrees. Gold wings open. You recover 8 fuel and your next shot or ram within 1.5 seconds deals 25% more damage.
- Graze bullets above 260 speed for fuel and energy. A trail spends durability to intercept ordinary bullets. Beams, blast zones and wave rings pass through.
- **Space** triggers overdrive. Hits, drifts and grazes refill energy. Ordinary overheat lockout prevents activation.
- With Rangefinder or Far Lens, two muzzle ticks mark 610 pixels. A green reticle arc predicts long range and a gold flash confirms it. Range uses straight-line distance from launch to impact. Chime Pair draws a circle 220 pixels beyond the target. The near arc turns green when the mark is ready, shield is below maximum and speed reaches 300. Half Moon checks shield at impact. Moonwell checks after paying for a shot. Empty shield preserves progress.

### Build around a maneuver

**Redline** overloads at 75% heat. At full heat you can keep firing for 5 seconds before lockout. Pay 5 shield per second, then armor down to 1. At the higher rank you can sustain fire. Release the trigger to halve the cost. Cooling starts after 3 seconds without firing. A new shot resets that timer. Payments restart the 3-second shield recovery delay. If you cannot pay, the gun locks. Overdrive does not waive the cost.

**Chronos** earns 3 energy per gun hit outside overdrive. Full energy gives 8 seconds. At the higher rank, start at 25 energy or more for a proportional duration. Press **Space** again to bank the rest. After depletion, spend 10 shield or armor per second for up to 3 more seconds. Shield pays first. You keep at least 1 armor. Each extension pauses shield recovery for 1 second.

**Vanguard** lets you chain rams while shielded. A dash ram restores **3%** of maximum shields. Land a precision ram within 0.15 seconds of ignition for **5%** instead. Both share a 0.8-second cooldown. After a rebound, aim, release **Shift** and press it again within 0.6 seconds. The gold arc closes toward your aim. A press during the first 0.13 seconds stores that heading until the kickback ends. Ignition spends fuel, cancels sideways drift and launches at full speed. Hit again to repeat, even against the same target. The chain counts up to five. Holding the first boost will not retrigger it.

## The voyage

Clear the wave to win. Check the next formation on the right at the dock. Each run draws four different bosses from seven for waves **4, 8, 14 and 15**. Clear the escorts first. In the final battle, watch for a sequence that marks three places along your route for delayed blasts.

After each of the first three bosses, choose one of three free modules at tier **3, 5 or 6**, respectively. Active factions get priority. Inspect a card and click its button to take it, or use left, right and **Enter**. Replace cargo if necessary. A third copy can still trigger Discovery.

Each reward carries an **Ordeal**. Reforge raises enemy durability. Frenzy raises enemy damage. Plating reduces damage until you expose the target. The effect starts on the next wave, stacks multiplicatively and carries through bosses and Endless.

The first wave scores 100. Later scores use 100 times enemy durability, damage and Ordeal score multipliers, rounded once per wave. Flight chains are rated separately. Ordeal ranks I, II and III grant 1, 2 or 3 temporary credits and multiply future scores by 1.05, 1.10 or 1.15. Temporary credits are spent first at the next dock and cannot go into Cold Vault.

## Dock

Press **Tab** on the opening pool screen to see exclusions and **Enter** to dock. Three major and four minor factions are restricted each run. A module with a major badge is filtered by that badge. A minor-only module leaves the pool if all its badges are restricted. Modules still in the pool keep every badge.

- Click a shop item to inspect, then click again to buy. Right-click to compare standard and elite versions. **R** rerolls. **F** freezes unsold stock for the next dock or thaws it. The shop can level once per visit. Tiers 3 and 5 add shelf space.
- Income rises from 4 to 10. A reroll normally costs 1. Ordinary gear costs 2 to 4 and consumables cost 1 to 4. Sell standard gear for 1 and elites for 3. Unbanked credits expire when you leave. Cold Vault banks 2 first, then Drydock checks what is left.
- Gold sweeps mark models you own. Three gold diamonds mean a purchase will merge three copies into one elite and offer a **Discovery**. Choose one of three rewards. Gold double borders mark elites.
- Drag from cargo to a slot or swap with the item inside it. Any module fits any of the eight slots. Weapon, Engine, Shield and Core each have two. A partner is the active module in the other slot of the same pair. Position matters when an effect specifies it.
- Click a faction on the left to view the current run's pool by tier. Dim rows require higher shop tiers. Gold stars mark owned models. Click an entry to inspect, and press **Esc** to back out one level.
- Factions count different models. Major factions activate at 3 and upgrade at 6. With two Honor pieces those thresholds fall to 2 and 5. Stacks remain when gear is removed. Named factions may receive stacks in advance. Effects that require an active faction check it at the time of the trigger. Fortune, Dividend and Research count in cargo. Only effects labeled for cargo work there.
- Some combat modules scale with up to 60 stacks of a specified active minor faction. Tier and quality alone do not grant damage or armor. Click Etch to check damage at ten marks. Last Lens also shows damage at full shield.
- You get **two rescues** per voyage. After defeat, retry with **R** or return to the previous dock for a refit. Either choice spends one rescue. Returning restores the shop, credits and enemy formation from before launch. Defeat does not pay out.

### Special orders

Instant effects resolve on purchase. Cargo modules work straight from the hold. Orders remember their target between docks. Select it again to cancel. Refitting can pause an order until its target is active again.

- **Berth Mark** holds individual offers and takes 1 credit off each on your next manual reroll. **Manifest** carries your reservation and its free reroll to the next dock.
- **Recast** stocks a copy of a standard module in a weapon slot on your next manual reroll. Elite Recast can copy from any fitted slot. Pick a model up to your shop's tier.
- **Relic Hunt** stocks your chosen major faction at shop tier on a paid reroll. **Joint Order** gives your chosen minor faction stacks on three paid rerolls per dock.
- **Cradle** trades standard cargo for a module from the same faction. **Second Look** lets you redraw a Discovery of your choice.
- **New Colors** can appear in a tier 6 shop or as a wave 14 reward. It grants one eligible faction, excluding Solo, Honor, Fortune, Research and Dividend. Pick a fitted module without that badge. Confirm to add it. The badge survives moves and triples but leaves with a sold or replaced module. This item is excluded from Discovery rewards.

### What to look for in flight

- **Sun Arrow** sends a gold reflection back along your shot 0.4 seconds after a shielded hit. Fly within 72 pixels of the lit return path to restore 12 shield, or 18 with the elite version. A cyan hexagon confirms recovery.
- **Fifth Line** pierces on the second direct hit against the same hull within 3 seconds. Missing or switching targets does not erase the first hit. Five short ribs light up on the gun.
- **Near Miss** in a Weapon slot costs extra shield against ordinary bullets. Graze one to gain 3 seconds of piercing damage. In another slot, a graze or block can grant an outer shield.
- **Star Pulse** stores stars as you keep firing after a hit. Release for 0.2 seconds to spread your wings and fire for 1 second per star. Swing your aim to fan the shots.
- **Annealer** needs 75% heat. Stop firing and cool naturally to 45%. Fire again within 4 seconds of the muzzle closing for a piercing beam lasting up to 3 seconds. Releasing stops the beam while its timer continues.
- **Transcribe** requires Etch. At ten purple marks on a hull, keep aim on it and release for 0.3 seconds within the next 4 seconds. Six marks peel away in four beats.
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

Watch the boss bar for the phase, move and windup. Dashed warnings become solid when live. Counters briefly stagger a boss. A phase change clears marks on the old shell but preserves faction stacks. Cyan safe zones lock in when the warning begins. Keep your entire shield inside.

### Sunray

Stay between the cyan lines at the phase change. After a dive, cross the gold ring above 260 speed to stagger the boss. In phase two, watch for delayed dives and returning feathers. After it sees you wrap, it may lunge at the exit.

### Lantern Jelly

Stay in the cyan band between pressure zones. Gold eyes follow the real body when it swaps places. Decoys can fire. Look for gold points on both sides of a filament and destroy the bead to cut the line. Break two decoys or two beads within one move to interrupt. The tide reverses with a different opening.

### Ouroboros

Ten segments form five pairs that protect the head. Each pair has a gold weak point. Break one segment to remove its partner. The gaps rotate with the cage. Escape when the core lights. During transition, hide behind either scale. In phase three both fire lines share a cyan gap. Broken segments give you more room.

### Midnight Clock

Leave the center and follow the cyan sector as it shifts. When reversing star shots gain cyan rings, dash through one to turn back its group, recover 18 shield and 12 fuel and expose the core. You can do this once per cast. Beware the inner pulse and the sweeping second hand.

Your recent path can replay in reverse. Wraps split the replay but the blasts remain. Shoot the gold diamond pendulum to break tracking. During the twelve chimes, the purple bar shows delayed damage. Break a tower to cancel its beam and settle part of the damage. Break both to settle the rest, end the chimes and release the bouncing boundary.

### Forge Crab

Break a claw to open that side of the closing gate. Destroy both to stagger the boss. Keep changing course as hammers predict your path. Follow the cyan casting lane between hot fragments during transition.

### Star Lyre

Lit pins tell you which strings will cut across your path on the beat. Break a pin to cut its string. Break two in one round to stop the performance. Watch for returning rings. Fly into the cyan band during transition.

### Mirror Moth

The body and ice-blue reflection take turns diving. The path between them deals damage when they swap. Shatter the reflection to interrupt. Mirror rain falls symmetrically on both sides of your path. Either cyan mirror is safe during transition.

## License and source

Aegis Grid is distributed under the GNU General Public License version 3 only (GPL-3.0-only). See LICENSE.txt. Download the corresponding source from the same release page as the game.

The Godot engine is distributed under the MIT license. See GODOT_LICENSE.txt and GODOT_COPYRIGHT.txt for engine and third-party notices. Flight Lab CN is a renamed subset of Source Han Sans CN Medium. See OFL.txt for the SIL Open Font License.
