<p align="center">
  <a href="README.md">简体中文</a>　·　<strong>English</strong>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid-en.jpg" alt="Aegis Grid · 星轨协议" width="100%">
</h1>

<p align="center">
  <strong>Windows x64</strong> · Single player · English / 简体中文 · Demo 0.8.0
</p>

<p align="center">
  <a href="#play-the-demo">Play</a> · <a href="#controls">Controls</a> · <a href="#run-from-source">Source</a> · <a href="#publish-on-github">Publish</a>
</p>

**Aegis Grid (星轨协议)** is a 2D bullet hell shooter built around momentum. Cut thrust and keep sliding. Swing the nose around to fire at a pursuer, then drift across the next volley to catch the bullets in your wake.

## Play the demo

Open the latest build under **Releases** in this repository. Under **Assets**, download `Aegis-Grid-Windows-x86_64.zip`, extract the entire archive and run **星轨协议.exe**. The Windows build runs without the Godot editor.

Start with **Flight School**, then try **Maneuvers** to practice perfect drifts and chain rams. Choose **Start Run** to set out or **Continue** to pick up where you left off. The [flight manual](docs/Play.md) covers controls, builds and boss counters.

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
| Toggle all audio or just the music | <kbd>M</kbd> or <kbd>B</kbd> |

Open **Settings** from the title screen or pause menu. The game starts in Simplified Chinese on Chinese systems and in English elsewhere. Switch language, set the window size, go fullscreen, reduce motion or mix master, music and effects levels. You can rebind eight actions. Aim and pause stay fixed. Choose **Apply** to save or <kbd>Esc</kbd> to cancel.

<details>
<summary>View settings</summary>

![Display, audio and control settings](docs/images/settings-en.jpg)

</details>

<details>
<summary>Saving, resuming and importing progress</summary>

The game saves automatically. If you quit mid-battle, you resume at the start of that wave. Close the game before backing up the `voyage-*` files and `settings.cfg` in this folder.

```text
%APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
```

If there is no 0.8.0 save, the game checks 0.7.1 and then 0.7.0 for a run, victories and enemy encounters. It writes future progress to separate files.

</details>

## Run from source

Import [project.godot](project.godot) in the standard edition of **Godot 4.7.1**. Wait for the initial asset import, then press <kbd>F5</kbd>. The project uses the GL Compatibility renderer and starts in [Game.tscn](src/app/Game.tscn).

<details>
<summary>Tests and local Windows builds</summary>

Run these commands in PowerShell 7 at the repository root. Put the Godot console executable on PATH, or pass its full path with `-Godot`. Install the matching Godot export templates before exporting.

```powershell
# Check the tutorials and visual feedback
./tools/Test-FlightLab.ps1 -Suite Pilot,Visual

# Full suite on a machine with graphics support
./tools/Test-FlightLab.ps1 -Graphics

# Export, smoke-test and package the game in build/
./tools/Export-FlightLab.ps1

# Build a separate Windows archive with an itch app launcher manifest
./tools/Export-FlightLab.ps1 -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) runs the headless suite by default. [Export-FlightLab.ps1](tools/Export-FlightLab.ps1) accepts `-OutputDirectory` for a custom destination.

</details>

### Publish on GitHub

Choose **Actions → Windows Release → Run workflow**, select the branch and keep the defaults. The workflow reads the project version, runs the tests, exports the Windows x64 build and publishes the ZIP and `SHA256SUMS.txt` to GitHub Releases.

- To test a build, uncheck **发布到 GitHub Releases**. The ZIP is available under **Artifacts** on the workflow run.
- Pushing a matching version tag such as `v0.8.0` also publishes a release. Use a new build number such as `v0.8.0+1` to repackage the same version. The workflow leaves existing tags in place.

[Release workflow](.github/workflows/release.yml) · [Flight manual](docs/Play.md) · [Architecture (Chinese)](docs/架构.md)

## License

Except where third-party notices specify otherwise, this project is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

- Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005, distributed under the [SIL Open Font License](assets/fonts/OFL.txt).
- The Godot engine is distributed under the [MIT License](docs/licenses/GODOT_LICENSE.txt) with [third-party notices](docs/licenses/GODOT_COPYRIGHT.txt).
