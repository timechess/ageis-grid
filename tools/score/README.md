# Parallax · Aegis Grid soundtrack

Parallax is the default soundtrack for Aegis Grid. Each of its seven cues has four layers. [charts.py](charts.py) contains the harmony, written melodic phrases, tempo and form. [synthesize.py](synthesize.py) creates the oscillators, percussion, dynamics and stereo space in code. The renderer takes no input recordings, MIDI files, soundfonts, pretrained weights or network resources. The generator and score are distributed with this project under GPL-3.0-only. Generative AI assisted in composition and programming.

The Windows build and Godot project already include the 28 encoded Ogg Vorbis stems. You only need the following tools to edit or re-render this score.

1. Use Python 3.11 or newer with NumPy, SciPy, pyloudnorm and FFmpeg built with libvorbis on PATH.
2. From the repository root, render into a fresh directory outside the Godot project.

```powershell
python -m pip install -r tools/score/requirements.txt
python tools/score/synthesize.py ../parallax-stems --jobs 2
```

3. Compare the result before replacing any files. Each of the seven folders in the output maps to the folder with the same name in `assets/audio/bgm/`. Preserve Godot's .import files. Reimport with the editor and run the Music and Signal tests. Minor differences between codec and math-library versions can affect binary digests.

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

《星轨协议》的默认配乐 Parallax 由七首四声部合成曲组成。旋律、和声、编排和节奏参数在 charts.py，乐器、鼓组和混音算法在 synthesize.py。合成器无需外部采样、参考录音、模型或联网。项目已附全部 28 条 OGG 分轨，运行和导出游戏不必安装音乐制作工具。修改乐谱时可按上方命令渲染到新的空目录。替换音乐时保留各分轨的 .import 文件，再用 Godot 重新导入并验证循环和混音。
