# Parallax · Aegis Grid legacy soundtrack

Parallax was the soundtrack used through version 0.9.0. Each of its seven cues has four layers. [charts.py](charts.py) contains the harmony, written melodic phrases, tempo and form. [synthesize.py](synthesize.py) creates the oscillators, percussion, dynamics and stereo space in code. The renderer takes no input recordings, MIDI files, soundfonts, pretrained weights or network resources. The generator and score are distributed with this project under GPL-3.0-only. Generative AI assisted in composition and programming.

These tools reproduce the legacy score. The [current score](../../README.en.md#soundtrack) ships with the game and needs no extra tools.

1. Use Python 3.11 or newer with NumPy, SciPy, pyloudnorm and FFmpeg built with libvorbis on PATH.
2. From the repository root, render into a fresh directory outside the Godot project.

```powershell
python -m pip install -r tools/score/requirements.txt
python tools/score/synthesize.py ../parallax-stems --jobs 2
```

3. Keep the rendered stems separate from the current game assets. The arrangements and loop lengths changed in 0.9.1. Minor differences between codec and math-library versions can affect binary digests.

| Scene | Cue | Tempo | Bars |
| --- | --- | --- | --- |
| Title | Parallax | 88 | 32 |
| Dock | Lantern Pier | 78 | 32 |
| First waves | Free Return | 116 | 40 |
| Later waves | Three to Port | 129 | 48 |
| Guard | Iron Meridian | 138 | 48 |
| Boss | In Escapement | 149 | 56 |
| Finale | Last Occultation | 156 | 64 |

The engine starts Orbit, Keys, Drive and Pulse at the same sample. It lifts the melody and rhythm during long chains, brings out the sequencer in overdrive and shifts the mix through boss phases. Each part loops independently at 44,100 Hz with a shared frame count for the cue.

## 中文说明

《星轨协议》0.9.0 的配乐 Parallax 由七首四声部合成曲组成。旋律、和声、编排和节奏参数在 charts.py，乐器、鼓组和混音算法在 synthesize.py。合成器无需外部采样、参考录音、模型或联网。按上方命令可将旧版分轨渲染到一个独立的空目录。0.9.1 的[配乐](../../README.md#配乐)已更换编排和循环长度，请勿用旧版分轨覆盖游戏资源。
