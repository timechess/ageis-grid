<p align="center">
  <strong>简体中文</strong>　·　<a href="README.en.md">English</a>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid.jpg" alt="星轨协议 · Aegis Grid" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · 单人 / 桌面端 2 至 4 人合作 · 简体中文 / English · 试玩版 0.9.3
</p>

<p align="center">
  <a href="#下载试玩">下载试玩</a> · <a href="docs/试玩说明.md">飞行手册</a> · <a href="#从源码运行">运行源码</a> · <a href="docs/架构.md">代码导览</a>
</p>

**《星轨协议》** 是一款以惯性飞行为核心的 2D 弹幕射击游戏。松开推进键，星舰仍会向前滑行。趁这段时间调转舰首，向身后的追兵开火，再用一次漂移把尾迹横在弹幕前。

## 下载试玩

[在 itch.io 玩单人版](https://timechess.itch.io/aegis-grid) · [查看已发布版本](https://github.com/timechess/ageis-grid/releases)

**[0.9.3 全面优化](docs/releases/0.9.3.md)**

下载时在 **Assets** 中选择对应的 ZIP。使用键盘和鼠标，桌面版请完整解压。

| 平台 | 下载文件 | 启动方式 |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | 双击 `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | 在解压目录执行 `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | 上传到静态网站，或解压后启动本地 HTTP 服务 |

Linux 解压工具若丢失执行权限，先执行 `chmod +x AegisGrid.x86_64`。本机网页试玩可在 Web 解压目录运行 `python3 -m http.server 8000 --bind 127.0.0.1`，再打开 [本地页面](http://127.0.0.1:8000/)。浏览器需支持 WebGL 2，点击游戏后开始接收输入和播放声音。

[标题页](docs/images/title.jpg)的「飞行教程」从驾驶讲到连续冲撞。演示中可点击右上角编号或按 <kbd>1</kbd> 至 <kbd>7</kbd> 直接选课。按 <kbd>U</kbd> 可以查看更新日志。

## 联机航程

Windows 和 Linux 桌面版可在同一局域网内组队。每人独立装配和作战，各防区的残敌会合并进入实时联防。联防期间保留已有的阵营效果，无法获得新层数。观战画面在本机实时绘制。四场首领战的本体和部位耐久全队共享。战后可查[全队伤害排名](docs/images/coop-ranking.png)和本舰的叠层明细。第 15 波合并全队防线，三分钟后每点再撑一秒。联机独立记录编队通关，不影响单人航程进度和评分。

在「联机航程」点「对局域网开放」。端口可留空自动分配，也可自行指定。好友在右侧「局域网房间」点「加入」，找不到房间时可粘贴 `IP:端口` 直连。房间没有密码，请在可信网络中开放。手动联机由房主选择困难、极限或王牌，房间列表会显示难度。自律联机固定困难。全员准备好后由房主开航。请保留程序旁的 WebRTC 库。详见[组队与部署](docs/0.9/组队与部署.md)。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/coop-lan.jpg"><img src="docs/images/coop-lan.jpg" alt="通过局域网列表找到房主，也可以输入 IP 和端口" width="100%"></a><br>
      <strong>局域网组队</strong><br>房主开放端口，好友在列表中加入
    </td>
    <td width="50%" align="center">
      <a href="docs/images/coop-clock.jpg"><img src="docs/images/coop-clock.jpg" alt="四人挑战零时天文钟，左侧显示队员状态，顶部显示共享血条" width="100%"></a><br>
      <strong>共享首领血条</strong><br>各自躲开炮火，一起击败零时天文钟
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/coop-defense.png"><img src="docs/images/coop-defense.png" alt="四人联防中队友接手，场上五艘敌舰，还有两艘后备" width="100%"></a><br>
      <strong>实时联防</strong><br>观战时能看到自己防区还剩几艘敌舰
    </td>
    <td width="50%" align="center">
      <a href="docs/images/coop-draft.png"><img src="docs/images/coop-draft.png" alt="赏金轮选中的六组敌舰与队友已选的编队" width="100%"></a><br>
      <strong>赏金轮选</strong><br>挑下一波增援，打掉整组最后一艘的人拿赏金
    </td>
  </tr>
</table>

## 单人航程

单人新航程默认普通，也可选简单或困难。游戏记住上次选择。首次出击会推荐飞行教程。插件图鉴可按 **F** 筛选阵营，按阶位从低到高浏览。货舱满时，奖励暂存并亮起红光，出击前装配或卖出插件即可自动领取。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/drift.jpg"><img src="docs/images/drift.jpg" alt="镜蝶之间的红色光束，星舰正向侧方漂移" width="100%"></a><br>
      <strong>双相镜蝶</strong><br>横移避开镜像连线
    </td>
    <td width="50%" align="center">
      <a href="docs/images/clock.jpg"><img src="docs/images/clock.jpg" alt="零时天文钟展开金色星盘与环形炮阵" width="100%"></a><br>
      <strong>零时天文钟</strong><br>从旋转炮阵中找空隙
    </td>
  </tr>
</table>

**突破 15 波敌舰。** 舰首和飞行方向可以分开控制。尾迹能拦住普通子弹，光束却会穿透它。在允许穿屏的战场上，向外飞近边界，星舰就会沿蓝色弧光穿到另一侧。第 4、8、14、15 波从七位首领中抽取四位，同一航程不会重复。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/dock.jpg"><img src="docs/images/dock.jpg" alt="休整港的商店、舰体装配与货舱" width="100%"></a><br>
      <strong>休整港</strong><br>八个槽位搭配阵营羁绊
    </td>
    <td width="50%" align="center">
      <a href="docs/images/discovery.jpg"><img src="docs/images/discovery.jpg" alt="三连后在回收展台对照三件奖励" width="100%"></a><br>
      <strong>三连发现</strong><br>合成精锐，再选一件奖励
    </td>
  </tr>
</table>

**先选策略，再进休整港。** 主航程和自律航程可从 24 项策略中任选一项。联机随机排定选择顺序，每人选择不同策略。选择时可查看累计通关次数，队友能认出你常用的策略旗帜。详见[局前策略](docs/试玩说明.md#局前策略)。

**用八个槽位改变飞法。** 图鉴收录 18 个阵营、153 款插件，每局开放的货池不同。集齐三件同型号的普通插件即可合成精锐，再从三件奖励中挑一件。装配位和货舱里的精锐都有金框。想靠漂移输出，可以让彗尾航社的焰流反复扫过敌舰，引发聚爆。想贴身作战，可以用破阵舰团在撞开后重新点火，最多连撞五次。

**离港前查看敌情。** 在休整港右侧悬停查看下一波敌舰。打开[敌人图鉴](docs/images/enemies.jpg)可以看交战示意，按空格对照同类敌舰的属性。首领页会标出换相时的剩余耐久。

**单人通关后可以进入无尽。** 装配会锁定，之后没有休整和救援。最后一次离港前，记得给这套构筑留下足够的续航。

## 特别航线

从标题页进入「特别航线」。网页版可单人游玩全部三条航线。[试玩说明](docs/试玩说明.md#特别航线)列出了各航线的操作和存档规则。

| 航线 | 驾驶 | 玩法 |
| --- | --- | --- |
| 深空远征 | 单人手动 | 每波三选一。三张补给可能同为战力插件，也可能都强化阵营 |
| 自律航程 | 星舰自主作战 | 你负责整备。防线强度由所选策略决定，可单人出航或局域网组队 |
| 王牌试炼 | 单人手动 | 初始星舰连战七位首领，护甲不恢复。每轮重新抽签，可随时保存离开 |

## 驾驶

| 操作 | 按键 |
| --- | --- |
| 转动舰首、瞄准 | 移动鼠标 |
| 推进，松开后滑行 | <kbd>W</kbd> |
| 主炮连射 | 按住鼠标左键 |
| 加力，高速转向时点火漂移 | <kbd>Shift</kbd> |
| 启动超频 | <kbd>空格</kbd> |
| 休整港刷新或冻结 | <kbd>R</kbd> 或 <kbd>F</kbd> |
| 三连发现 | 单击领取，或 <kbd>←</kbd> <kbd>→</kbd> 选择、<kbd>Enter</kbd> 确认 |
| 敌人图鉴 | 方向键或滚轮浏览，<kbd>空格</kbd> 切换战术或技能页 |
| 星舰配置 | <kbd>Esc</kbd> 查看插件与阵营。单人战斗暂停，王牌试炼只暂停 |
| 联机表情 | 点按 <kbd>T</kbd> 打开，或按住指向表情，松开发送 |
| 全部静音或仅静音配乐 | <kbd>M</kbd> 或 <kbd>B</kbd> |

标题页和暂停菜单都可以打开 **设置**。首次运行按系统语言选择简体中文或英文。可切换全屏、精简动效、分别调整总音量、音乐和音效。桌面版可选择窗口尺寸，网页版适应嵌入区域。右侧可改绑飞行、货架和静音共八项操作。选「应用」保存，或按 <kbd>Esc</kbd> 取消。

<details>
<summary>查看设置界面</summary>

![显示、音量和按键设置](docs/images/settings.jpg)

</details>

<details>
<summary>存档、继续航程与旧版进度</summary>

单人航程、深空远征和单人自律航程在战斗中退出后，从本波开头继续。王牌试炼从当前首领开战时继续。备份前请退出游戏，复制相应目录里的 `voyage-*`、`survival-*`、`auto-*`、`rush-*` 和 `settings.cfg`。

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

网页版使用浏览器站点存储，与桌面存档独立。Linux 设置了 XDG_DATA_HOME 时，使用该目录代替 ~/.local/share。

</details>

## 从源码运行

规则分层与扩展入口见[代码架构](docs/架构.md)。

用 **Godot 4.8 标准版**导入 [project.godot](project.godot)，等待资源导入完成后按 <kbd>F5</kbd>。工程使用 GL Compatibility 渲染器。主场景是 [Game.tscn](src/app/Game.tscn)。

<details>
<summary>测试与三端导出</summary>

在 PowerShell 7 中进入项目根目录。将 Godot 控制台程序加入 PATH，或给脚本传入 `-Godot` 和程序的完整路径。打包需要 Python 3.9 或更高版本，以及所选平台的 Godot 4.8 导出模板。

桌面发布统一使用 Godot 4.8 stable 和 GDNC。Windows x64 构建机首次打包前运行 `python tools/install_gdnc.py`，再用下方脚本导出。脚本在临时工程内编译游戏和联机脚本，检查原生库及 WebRTC 依赖。解压时保留整个目录，不能只复制可执行文件。Web 版继续使用 4.8 单线程模板。

```powershell
# 查看分组，日常回归运行 Core、Coop 和 AI
./tools/Test-FlightLab.ps1 -List
./tools/Test-FlightLab.ps1

# 改动插件后，单独验证基础规则和自律驾驶
./tools/Test-FlightLab.ps1 -Group Core,AI

# 联机回归，或启用图形设备跑日常回归
./tools/Test-FlightLab.ps1 -Group Coop
./tools/Test-FlightLab.ps1 -Graphics

# 单独研究平衡，导出逐波样本
./tools/Test-FlightLab.ps1 -Group Balance -Runs 60 -Seed 20261222 -CurveCsv ./curve.csv

# 真实双进程联机，完整跑过 15 波
python tools/test_coop.py --godot Godot_v4.8-stable_win64_console.exe --players 2

# 导出、启动检查、打包，默认写入 build/
./tools/Export-FlightLab.ps1

# 单独导出 Linux，并附上 itch 应用启动清单
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) 默认无界面运行，平衡组需单独选择。用 `-Suite Pilot,Visual` 仍可单独运行教程与视觉检查。[Export-FlightLab.ps1](tools/Export-FlightLab.ps1) 支持用 `-OutputDirectory` 指定输出目录。在 Linux 上可直接执行 `python3 tools/export.py --godot godot --platforms linux web`。省略平台参数时导出三端。详见[测试与发布约定](docs/架构.md#测试与发布约定)。

</details>

### 在 GitHub 发布

进入 **Actions → Game Release → Run workflow**，选择分支。默认读取工程版本，跑完测试后导出三端，检查 Web 包入口，分别在 Windows 和 Ubuntu 上启动桌面包，再将三个 ZIP 和 `SHA256SUMS.txt` 发布到 Releases。

- 只想试构建时，取消勾选「发布到 GitHub Releases」，在本次运行的 **Artifacts** 下载产物。
- 新版本可直接推送与工程版本匹配的标签，例如 `v0.9.3`。同一版本需要重新打包时，使用新标签，例如 `v0.9.3+1`。发布不会移动已有标签。

[工作流配置](.github/workflows/release.yml) · [版本与发包说明](docs/架构.md#打包与发布)

## 配乐

全套配乐共 13 首，涵盖标题、图鉴与记录、休整、三段普通战和七位首领的战斗。游戏按连击和超频状态实时调整四条分轨，首领换相时切入下一段变奏。原曲由 Suno 生成，经过本地剪辑、分轨和混音后接入游戏。成品音轨已随项目提供。详见[飞行手册](docs/试玩说明.md)和[配乐控制脚本](src/audio/FlightMusic.gd)。

## 战斗音效

逐光鳐换相时，每掠过一次，破风声就沿它的航线移动。提前打碎鸣弦天琴的弦钉，光弦与拨弦声会一起消失。命中时能听到短促的金属敲击。手动瞄准时，打中弱点会在准星四角闪出琥珀色标记。连射时相邻的命中声会合并，遇到来袭预警时配乐会短暂减弱。

[音效制作脚本](tools/ForgeCombat.py)在本地剪辑、分层混合 ElevenLabs 素材与合成音色。项目已包含成品音效，游玩时无需连接音频服务。

## 许可

除另有标注的第三方内容外，本项目采用 [GNU 通用公共许可证第 3 版](LICENSE)（`GPL-3.0-only`）。

- Flight Lab CN 是思源黑体 CN Medium 2.005 的重命名子集，适用 [SIL 开放字体许可证](assets/fonts/OFL.txt)。
- Godot 引擎适用 [MIT 许可证](docs/licenses/GODOT_LICENSE.txt)，另附[第三方声明](docs/licenses/GODOT_COPYRIGHT.txt)。
- 桌面版附带 [Godot WebRTC Native 与所用库的声明](addons/webrtc_native/NOTICE.md)和相应许可证。
