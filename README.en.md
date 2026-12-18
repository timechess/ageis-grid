<p align="center">
  <a href="README.md">简体中文</a>　·　<strong>English</strong>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid-en.jpg" alt="Aegis Grid · 星轨协议" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · Single player · English / 简体中文 · Demo 0.8.0
</p>

<p align="center">
  <a href="#play-the-demo">Play</a> · <a href="#controls">Controls</a> · <a href="#run-from-source">Source</a> · <a href="#publish-on-github">Publish</a>
</p>

**Aegis Grid (星轨协议)** is a 2D bullet hell shooter built around momentum. Cut thrust and keep sliding. Swing the nose around to fire at a pursuer, then drift across the next volley to catch the bullets in your wake.

## Play the demo

Open **Releases** and choose a ZIP under **Assets**. Use a keyboard and mouse. Extract the whole desktop archive before launching.

| Platform | Archive | Launch |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | Run `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | Run `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | Host the files on a web server or upload the ZIP to itch.io |

If the Linux executable loses its permissions, run `chmod +x AegisGrid.x86_64`. For local Web play, run `python3 -m http.server 8000 --bind 127.0.0.1` inside the extracted Web folder and open [the local page](http://127.0.0.1:8000/) in a WebGL 2 browser. Click inside the game to enable input and audio.

**Flight School** covers basic flight through chain rams. During a demo, click a lesson number or press <kbd>1</kbd> through <kbd>7</kbd> to jump to that lesson. Choose **Start Run** to set out or **Continue** to pick up where you left off. The [flight manual](docs/Play.md) covers controls, builds and boss counters.

## A run through the fleet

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

**Survive 15 waves.** Aim independently of your direction of travel. Your trail intercepts ordinary bullets, but beams cut straight through it. Where the arena wraps, fly off one edge to reappear on the other. Each run draws four different bosses from a roster of seven for waves 4, 8, 14 and 15.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/dock-en.jpg"><img src="docs/images/dock-en.jpg" alt="Shop inventory and eight slots around the ship in the hangar" width="100%"></a><br>
      <strong>Dock</strong><br>Build around eight slots
    </td>
    <td width="50%" align="center">
      <a href="docs/images/discovery-en.jpg"><img src="docs/images/discovery-en.jpg" alt="Three module cards offered after a merge" width="100%"></a><br>
      <strong>Discovery</strong><br>Merge three, then pick a reward
    </td>
  </tr>
</table>

**Build a ship that fits how you fly.** The catalog has 121 modules across 18 factions. The shop pool changes each run. Collect three ordinary copies of a module to merge them into an elite and pick one of three rewards. **Comet** turns your drift trail into waves of fire that detonate on repeated hits. **Vanguard** lets you boost after each rebound to chain up to five rams.

**Take your last loadout into Endless.** Your build locks when you enter. There are no more dock visits or rescues, so plan for the long haul before you launch.

## Controls

| Action | Input |
| --- | --- |
| Turn and aim | Move the mouse |
| Thrust, release to coast | <kbd>W</kbd> |
| Fire continuously | Hold the left mouse button |
| Boost, or ignite during a sharp turn at speed to drift | <kbd>Shift</kbd> |
| Activate overdrive | <kbd>Space</kbd> |
| Reroll or freeze the shop | <kbd>R</kbd> or <kbd>F</kbd> |
| Pause or resume | <kbd>Esc</kbd> |
| Mute all audio or just the music | <kbd>M</kbd> or <kbd>B</kbd> |

Open **Settings** from the title screen or pause menu. The game starts in Simplified Chinese on Chinese systems and in English elsewhere. Switch language, go fullscreen, reduce motion or adjust the audio mix. Desktop builds offer window sizes. The Web build fits the embedded player. You can rebind eight actions. Aim and pause stay fixed. Choose **Apply** to save or <kbd>Esc</kbd> to cancel.

<details>
<summary>View settings</summary>

![Display, audio and control settings](docs/images/settings-en.jpg)

</details>

<details>
<summary>Saving, resuming and importing progress</summary>

The game saves automatically. If you quit mid-battle, you resume at the start of that wave. Close the game before backing up the `voyage-*` files and `settings.cfg` in the appropriate folder below.

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

Web saves use browser storage and stay separate from desktop saves. On Linux, XDG_DATA_HOME overrides ~/.local/share.

If there is no 0.8.0 save, the game checks 0.7.1 and then 0.7.0 for a run, victories and enemy encounters. It writes future progress to separate files.

</details>

## Run from source

Import [project.godot](project.godot) in the standard edition of **Godot 4.7.1**. Wait for the initial asset import, then press <kbd>F5</kbd>. The project uses the GL Compatibility renderer and starts in [Game.tscn](src/app/Game.tscn).

<details>
<summary>Tests and local builds</summary>

Run these commands in PowerShell 7 at the repository root. Put the Godot console executable on PATH, or pass its full path with `-Godot`. Packaging needs Python 3.9 or later and the matching Godot 4.7.1 export templates.

```powershell
# Check the tutorials and visual feedback
./tools/Test-FlightLab.ps1 -Suite Pilot,Visual

# Full suite on a machine with graphics support
./tools/Test-FlightLab.ps1 -Graphics

# Export, smoke-test and package the game in build/
./tools/Export-FlightLab.ps1

# Build just the Linux archive with an itch app launcher manifest
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) runs the headless suite by default. [Export-FlightLab.ps1](tools/Export-FlightLab.ps1) accepts `-OutputDirectory` for a custom destination. On Linux, run `python3 tools/export.py --godot godot --platforms linux web`. Omit the platform list to build all three targets.

</details>

### Publish on GitHub

Choose **Actions → Game Release → Run workflow** and select the branch. By default, the workflow reads the project version, runs the tests, builds all three ZIPs, checks the Web entry point and launches the desktop builds on Windows and Ubuntu. It then publishes all three ZIPs and `SHA256SUMS.txt` to GitHub Releases.

- To test a build, uncheck **发布到 GitHub Releases**. The packages are available under **Artifacts** on the workflow run.
- Pushing a matching version tag such as `v0.8.0` also publishes a release. Use a new build number such as `v0.8.0+1` to repackage the same version. The workflow leaves existing tags in place.

[Release workflow](.github/workflows/release.yml) · [Flight manual](docs/Play.md) · [Architecture (Chinese)](docs/架构.md)

## Soundtrack

[Parallax](tools/score/README.md) is the game's seven-track score. Each track has four layers mixed live as combos build, overdrive kicks in and bosses change phase. The audio is ready to play. The [charts](tools/score/charts.py) and [synthesizer](tools/score/synthesize.py) are included for editing the music.

## License

Except where third-party notices specify otherwise, this project is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

- Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005, distributed under the [SIL Open Font License](assets/fonts/OFL.txt).
- The Godot engine is distributed under the [MIT License](docs/licenses/GODOT_LICENSE.txt) with [third-party notices](docs/licenses/GODOT_COPYRIGHT.txt).
