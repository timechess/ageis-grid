<p align="center">
  <a href="README.md">简体中文</a>　·　<strong>English</strong>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid-en.jpg" alt="Aegis Grid · 星轨协议" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · Solo / 2–4 player desktop co-op · English / 简体中文 · Demo 0.9.3
</p>

<p align="center">
  <a href="#play-the-demo">Play</a> · <a href="#controls">Controls</a> · <a href="#run-from-source">Source</a> · <a href="#publish-on-github">Publish</a>
</p>

**Aegis Grid (星轨协议)** is a 2D bullet hell shooter built around momentum. Cut thrust and keep sliding. Swing the nose around to fire at a pursuer, then drift across the next volley to catch the bullets in your wake.

## Desktop co-op

In **Co-op voyage**, select **Open to LAN**. Leave the port blank for automatic selection or choose one yourself. Friends can select **Join** in the **LAN games** list or paste `IP:port` into the IP field and select **Join by IP**. Rooms have no password, so use a trusted network. The captain starts once everyone is ready. The captain chooses Hard, Extreme or Ace in the lobby. LAN listings show the selected difficulty. Autopilot co-op stays on Hard. Keep the WebRTC library beside the executable.

Fit your own ship and defend your lane. If a pilot goes down, watch the rest of the crew take over in real time. During joint defense, your faction stacks stay active but you can’t earn more. Bosses and their matching parts share health across lanes. The [standings](docs/images/coop-ranking-en.png) show each pilot’s share of the damage alongside your own stack gains. On wave 15, the crew pools its Defense. Each point buys one extra second after the three-minute countdown. See the [flight manual](docs/Play.md) for drafts, defense and co-op controls.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/coop-lan-en.jpg"><img src="docs/images/coop-lan-en.jpg" alt="Two LAN games listed beside the IP and port fields" width="100%"></a><br>
      <strong>LAN games</strong><br>Join a friend from the list or enter their IP and port
    </td>
    <td width="50%" align="center">
      <a href="docs/images/coop-clock-en.jpg"><img src="docs/images/coop-clock-en.jpg" alt="Four pilots facing Midnight Clock with a shared boss health bar" width="100%"></a><br>
      <strong>Shared boss health</strong><br>Dodge the barrage while the crew takes on Midnight Clock
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/coop-defense-en.png"><img src="docs/images/coop-defense-en.png" alt="Five enemy ships in play and two in reserve as a teammate takes over" width="100%"></a><br>
      <strong>Live joint defense</strong><br>Watch a teammate fight and see how many of your ships remain
    </td>
    <td width="50%" align="center">
      <a href="docs/images/coop-draft-en.png"><img src="docs/images/coop-draft-en.png" alt="Six bounty groups and the pilots who picked them" width="100%"></a><br>
      <strong>Bounty draft</strong><br>Pick reinforcements for the next wave. The last kill earns the full bounty.
    </td>
  </tr>
</table>

## Play the demo

[Play solo on itch.io](https://timechess.itch.io/aegis-grid) · [Browse releases](https://github.com/timechess/ageis-grid/releases)

**[0.9.3 · Overall Improvements](docs/releases/0.9.3.md)**

Choose a ZIP under **Assets**. Use a keyboard and mouse. Extract the whole desktop archive before launching.

| Platform | Archive | Launch |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | Run `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | Run `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | Host the files on a web server or upload the ZIP to itch.io |

If the Linux executable loses its permissions, run `chmod +x AegisGrid.x86_64`. For local Web play, run `python3 -m http.server 8000 --bind 127.0.0.1` inside the extracted Web folder and open [the local page](http://127.0.0.1:8000/) in a WebGL 2 browser. Click inside the game to enable input and audio.

**Flight School** covers basic flight through chain rams. During a demo, click a lesson number or press <kbd>1</kbd> through <kbd>7</kbd> to jump to that lesson. On the [title screen](docs/images/title-en.jpg), choose **Start Run** to set out or **Continue** to pick up where you left off. The [flight manual](docs/Play.md) covers controls, builds and boss counters.

## A run through the fleet

Solo voyages default to Normal and remember your last difficulty. The first voyage offers a Flight School reminder. Press **F** in the module catalog to filter by faction and browse in tier order. A red cargo warning means you have unclaimed rewards. Free a slot before launch to collect them.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/drift-en.jpg"><img src="docs/images/drift-en.jpg" alt="The ship drifts past the red beam connecting two mirrored moths" width="100%"></a><br>
      <strong>Mirror Moth</strong><br>Slip past the beam
    </td>
    <td width="50%" align="center">
      <a href="docs/images/clock-en.jpg"><img src="docs/images/clock-en.jpg" alt="An astronomical clock unfolds concentric rings of guns" width="100%"></a><br>
      <strong>Midnight Clock</strong><br>Find a gap in the guns
    </td>
  </tr>
</table>

**Survive 15 waves.** Aim independently of your direction of travel. Your trail intercepts ordinary bullets, but beams cut straight through it. In wrap arenas, fly toward a boundary to cross to the opposite side in a flash of blue. Each run draws four different bosses from a roster of seven for waves 4, 8, 14 and 15.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/dock-en.jpg"><img src="docs/images/dock-en.jpg" alt="Shop inventory and eight slots around the ship in the hangar" width="100%"></a><br>
      <strong>Dock</strong><br>Build around eight slots
    </td>
    <td width="50%" align="center">
      <a href="docs/images/discovery-en.jpg"><img src="docs/images/discovery-en.jpg" alt="Three rewards in the recovery bay after a merge" width="100%"></a><br>
      <strong>Discovery</strong><br>Merge three, then pick a reward
    </td>
  </tr>
</table>

**Choose a strategy before docking.** Pick one of 24 strategies in a regular voyage or Autopilot. In co-op, pilots pick in random order and each takes a different strategy. The picker shows your total clears. Your crew can see the frame on your chosen pennant. See [Strategies](docs/Play.md#strategies).

**Build a ship that fits how you fly.** The catalog has 153 modules across 18 factions. The shop pool changes each run. Collect three ordinary copies of a module to merge them into an elite and pick one of three rewards. A gold outline marks elite modules on your ship and in cargo. **Comet** turns your drift trail into waves of fire that detonate on repeated hits. **Vanguard** lets you boost after each rebound to chain up to five rams.

**Scout the next wave.** Hover over the ships on the right side of the dock for tactical advice. Open [Enemies](docs/images/enemies-en.jpg) to see a maneuver diagram, then press Space to compare ships of the same class. Boss entries show the health thresholds for phase changes.

**Take your last solo loadout into Endless.** Your build locks when you enter. There are no more dock visits or rescues, so plan for the long haul before you launch.

## Special Routes

Open **Special Routes** on the title screen. All three routes are available for solo play in the browser. The [flight manual](docs/Play.md#special-routes) covers controls and saves.

| Route | Pilot | Rules |
| --- | --- | --- |
| Deep Space | Solo, manual | Choose one of three supplies per wave. You may see three combat modules or three faction upgrades at once |
| Autopilot | Ship AI | Manage your ship in port. Your strategy sets your starting Defense. Fly solo or with a crew on a desktop LAN |
| Ace Trials | Solo, manual | Face seven bosses without armor repairs. Save mid-run. Each round reshuffles the order |

## Controls

| Action | Input |
| --- | --- |
| Turn and aim | Move the mouse |
| Thrust, release to coast | <kbd>W</kbd> |
| Fire continuously | Hold the left mouse button |
| Boost, or ignite during a sharp turn at speed to drift | <kbd>Shift</kbd> |
| Activate overdrive | <kbd>Space</kbd> |
| Reroll or freeze the shop | <kbd>R</kbd> or <kbd>F</kbd> |
| Discovery | Click to take a reward or select with <kbd>←</kbd> <kbd>→</kbd> and confirm with <kbd>Enter</kbd> |
| Enemies | Arrows or wheel to browse, <kbd>Space</kbd> to switch tactics or boss skills |
| Ship loadout | <kbd>Esc</kbd> for modules and factions. Pauses solo combat. In Ace Trials this only pauses the fight |
| Co-op stickers | Tap <kbd>T</kbd> to open the tray, or hold, point and release to send |
| Mute all audio or just the music | <kbd>M</kbd> or <kbd>B</kbd> |

Open **Settings** from the title screen or pause menu. The game starts in Simplified Chinese on Chinese systems and in English elsewhere. Switch language, go fullscreen, reduce motion or adjust the audio mix. Desktop builds offer window sizes. The Web build fits the embedded player. You can rebind eight actions. Aim and pause stay fixed. Choose **Apply** to save or <kbd>Esc</kbd> to cancel.

<details>
<summary>View settings</summary>

![Display, audio and control settings](docs/images/settings-en.jpg)

</details>

<details>
<summary>Saving, resuming and importing progress</summary>

Solo voyages, Deep Space and solo Autopilot resume at the start of the wave if you leave mid-battle. Ace Trials resumes at the start of the current boss fight. Close the game before backing up `voyage-*`, `survival-*`, `auto-*`, `rush-*` and `settings.cfg` in the appropriate folder below.

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

Web saves use browser storage and stay separate from desktop saves. On Linux, XDG_DATA_HOME overrides ~/.local/share.

</details>

## Run from source

Import [project.godot](project.godot) in the standard edition of **Godot 4.8**. Wait for the initial asset import, then press <kbd>F5</kbd>. The project uses the GL Compatibility renderer and starts in [Game.tscn](src/app/Game.tscn).

<details>
<summary>Tests and local builds</summary>

Run these commands in PowerShell 7 at the repository root. Put the Godot console executable on PATH, or pass its full path with `-Godot`. Packaging needs Python 3.9 or later and the matching Godot 4.8 export templates.

Desktop releases use Godot 4.8 stable with GDNC. Run `python tools/install_gdnc.py` once on a Windows x64 build host before using the export script. The script compiles the game and co-op code in a staging project and checks the native library and WebRTC dependencies. Extract the complete archive, including the PCK and shared libraries. Web uses the single-threaded 4.8 template.

```powershell
# List groups and run the regular headless checks
./tools/Test-FlightLab.ps1 -List
./tools/Test-FlightLab.ps1

# Run selected groups or add the graphical checks
./tools/Test-FlightLab.ps1 -Group Core,AI
./tools/Test-FlightLab.ps1 -Group Coop
./tools/Test-FlightLab.ps1 -Graphics

# Run a separate balance study and save per-wave data
./tools/Test-FlightLab.ps1 -Group Balance -Runs 60 -Seed 20261222 -CurveCsv ./curve.csv

# Two game processes, one 15-wave voyage over WebRTC
python tools/test_coop.py --godot Godot_v4.8-stable_win64_console.exe --players 2

# Export, smoke-test and package the game in build/
./tools/Export-FlightLab.ps1

# Build just the Linux archive with an itch app launcher manifest
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) runs Core, Coop and AI by default. Balance is opt-in. Use `-Suite Pilot,Visual` to select individual checks. [Export-FlightLab.ps1](tools/Export-FlightLab.ps1) accepts `-OutputDirectory` for a custom destination. On Linux, run `python3 tools/export.py --godot godot --platforms linux web`. Omit the platform list to build all three targets.

</details>

### Publish on GitHub

Choose **Actions → Game Release → Run workflow** and select the branch. By default, the workflow reads the project version, runs the tests, builds all three ZIPs, checks the Web entry point and launches the desktop builds on Windows and Ubuntu. It then publishes all three ZIPs and `SHA256SUMS.txt` to GitHub Releases.

- To test a build, uncheck **发布到 GitHub Releases**. The packages are available under **Artifacts** on the workflow run.
- Pushing a matching version tag such as `v0.9.3` also publishes a release. Use a new build number such as `v0.9.3+1` to repackage the same version. The workflow leaves existing tags in place.

[Release workflow](.github/workflows/release.yml) · [Flight manual](docs/Play.md) · [Architecture (Chinese)](docs/架构.md)

## Soundtrack

The 13-track score covers the title screen, archives, dock, three stretches of regular combat and seven boss fights. The game mixes four layers in response to combos and overdrive, then moves to a new arrangement at each boss phase. The source tracks were generated with Suno, edited locally, split into layers and mixed for the game. The project includes the finished audio. See the [flight manual](docs/Play.md) and [music controller](src/audio/FlightMusic.gd).

## Combat audio

Listen for Sunray sweeping across the stereo field on each of its four passes. Break one of Star Lyre’s pins early to silence its string and cancel the beam. A short metal knock confirms a hit. When aiming manually, look for amber marks around the reticle on a weak point hit. Nearby hits share one sound during sustained fire, and the music dips briefly for incoming attacks.

The [sound design tools](tools/ForgeCombat.py) edit and layer ElevenLabs recordings with synthesized sounds offline. The game includes the finished effects and plays them locally.

## License

Except where third-party notices specify otherwise, this project is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

- Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005, distributed under the [SIL Open Font License](assets/fonts/OFL.txt).
- The Godot engine is distributed under the [MIT License](docs/licenses/GODOT_LICENSE.txt) with [third-party notices](docs/licenses/GODOT_COPYRIGHT.txt).
- Desktop builds include [Godot WebRTC Native](addons/webrtc_native/NOTICE.md) and the licenses for its dependencies.
