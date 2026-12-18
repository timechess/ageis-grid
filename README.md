<p align="center">
  <strong>简体中文</strong>　·　<a href="README.en.md">English</a>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid.jpg" alt="星轨协议 · Aegis Grid" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · 单人 · 简体中文 / English · 试玩版 0.8.0
</p>

<p align="center">
  <a href="#下载试玩">下载试玩</a> · <a href="docs/试玩说明.md">飞行手册</a> · <a href="#从源码运行">运行源码</a> · <a href="docs/架构.md">代码导览</a>
</p>

**《星轨协议》** 是一款以惯性飞行为核心的 2D 弹幕射击游戏。 松开推进键，星舰仍会向前滑行。趁这段时间调转舰首，向身后的追兵开火，再用一次漂移把尾迹横在弹幕前。

## 下载试玩

打开本仓库的 **Releases**，在版本的 **Assets** 中选择对应的 ZIP。使用键盘和鼠标，桌面版请完整解压。

| 平台 | 下载文件 | 启动方式 |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | 双击 `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | 在解压目录执行 `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | 上传到静态网站，或解压后启动本地 HTTP 服务 |

Linux 解压工具若丢失执行权限，先执行 `chmod +x AegisGrid.x86_64`。本机网页试玩可在 Web 解压目录运行 `python3 -m http.server 8000 --bind 127.0.0.1`，再打开 [本地页面](http://127.0.0.1:8000/)。浏览器需支持 WebGL 2，点击游戏后开始接收输入和播放声音。

标题页的「飞行教程」从驾驶讲到连续冲撞。演示中可点击右上角编号或按 <kbd>1</kbd> 至 <kbd>7</kbd> 直接选课。按 <kbd>U</kbd> 可以查看更新日志。

## 一次航程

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

**突破 15 波敌舰。** 舰首和飞行方向可以分开控制。尾迹能拦住普通子弹，光束却会穿透它。在允许穿屏的战场上，飞出一侧就会从对侧出现。第 4、8、14、15 波从七位首领中抽取四位，同一航程不会重复。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/dock.jpg"><img src="docs/images/dock.jpg" alt="休整港的商店、舰体装配与货舱" width="100%"></a><br>
      <strong>休整港</strong><br>八个槽位搭配阵营羁绊
    </td>
    <td width="50%" align="center">
      <a href="docs/images/discovery.jpg"><img src="docs/images/discovery.jpg" alt="三连后展开的三张候选插件卡" width="100%"></a><br>
      <strong>三连发现</strong><br>合成精锐，再选一件奖励
    </td>
  </tr>
</table>

**用八个槽位改变飞法。** 图鉴收录 18 个阵营、121 款插件，每局开放的货池不同。集齐三个同型号普通件会合成精锐，并触发三选一。想靠漂移输出，可以让彗尾航社的焰流反复扫过敌舰，引发聚爆。想贴身作战，可以用破阵舰团在撞开后重新点火，最多连撞五次。

**通关后可以进入无尽。** 装配会锁定，之后没有休整和救援。最后一次离港前，记得给这套构筑留下足够的续航。

## 驾驶

| 操作 | 按键 |
| --- | --- |
| 转动舰首、瞄准 | 移动鼠标 |
| 推进，松开后滑行 | <kbd>W</kbd> |
| 主炮连射 | 按住鼠标左键 |
| 加力，高速转向时点火漂移 | <kbd>Shift</kbd> |
| 启动超频 | <kbd>空格</kbd> |
| 休整港刷新或冻结 | <kbd>R</kbd> 或 <kbd>F</kbd> |
| 暂停或继续 | <kbd>Esc</kbd> |
| 全部静音或仅静音配乐 | <kbd>M</kbd> 或 <kbd>B</kbd> |

标题页和暂停菜单都可以打开 **设置**。首次运行按系统语言选择简体中文或英文。可切换全屏、精简动效、分别调整总音量、音乐和音效。桌面版可选择窗口尺寸，网页版适应嵌入区域。右侧可改绑上表中除瞄准和暂停以外的八项操作。选「应用」保存，或按 <kbd>Esc</kbd> 取消。

<details>
<summary>查看设置界面</summary>

![显示、音量和按键设置](docs/images/settings.jpg)

</details>

<details>
<summary>存档、继续航程与旧版进度</summary>

游戏会自动保存。战斗中退出后，从本波开头继续。备份前请退出游戏，复制相应目录里的 `voyage-*` 文件和 `settings.cfg`。

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

网页版使用浏览器站点存储，与桌面存档独立。Linux 设置了 XDG_DATA_HOME 时，使用该目录代替 ~/.local/share。

尚无 0.8.0 存档时，按 0.7.1、0.7.0 的顺序尝试读取航程、通关记录和遭遇图鉴。新进度另存，旧版文件保留。

</details>

## 从源码运行

用 **Godot 4.7.1 标准版**导入 [project.godot](project.godot)，等待资源导入完成后按 <kbd>F5</kbd>。工程使用 GL Compatibility 渲染器。主场景是 [Game.tscn](src/app/Game.tscn)。

<details>
<summary>测试与三端导出</summary>

在 PowerShell 7 中进入项目根目录。将 Godot 控制台程序加入 PATH，或给脚本传入 `-Godot` 和程序的完整路径。打包需要 Python 3.9 或更高版本，以及所选平台的 Godot 4.7.1 导出模板。

```powershell
# 只检查教程和视觉反馈
./tools/Test-FlightLab.ps1 -Suite Pilot,Visual

# 有图形设备时运行完整回归
./tools/Test-FlightLab.ps1 -Graphics

# 导出、启动检查、打包，默认写入 build/
./tools/Export-FlightLab.ps1

# 单独导出 Linux，并附上 itch 应用启动清单
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) 不带参数时执行无界面回归。[Export-FlightLab.ps1](tools/Export-FlightLab.ps1) 支持用 `-OutputDirectory` 指定输出目录。在 Linux 上可直接执行 `python3 tools/export.py --godot godot --platforms linux web`。省略平台参数时导出三端。详见[测试与发布约定](docs/架构.md#测试与发布约定)。

</details>

### 在 GitHub 发布

进入 **Actions → Game Release → Run workflow**，选择分支。默认读取工程版本，跑完测试后导出三端，检查 Web 包入口，分别在 Windows 和 Ubuntu 上启动桌面包，再将三个 ZIP 和 `SHA256SUMS.txt` 发布到 Releases。

- 只想试构建时，取消勾选「发布到 GitHub Releases」，在本次运行的 **Artifacts** 下载产物。
- 新版本可直接推送与工程版本匹配的标签，例如 `v0.8.0`。同一版本需要重新打包时，使用新标签，例如 `v0.8.0+1`。发布不会移动已有标签。

[工作流配置](.github/workflows/release.yml) · [版本与发包说明](docs/架构.md#发布-windows-试玩包)

## 配乐

默认配乐 [Parallax](tools/score/README.md) 共七首。每首曲子的四条分轨随连击、超频和首领阶段实时混音。游戏已附音轨，修改编曲时可用随附的[曲谱](tools/score/charts.py)和[合成器](tools/score/synthesize.py)重新生成。

## 许可

除另有标注的第三方内容外，本项目采用 [GNU 通用公共许可证第 3 版](LICENSE)（`GPL-3.0-only`）。

- Flight Lab CN 是思源黑体 CN Medium 2.005 的重命名子集，适用 [SIL 开放字体许可证](assets/fonts/OFL.txt)。
- Godot 引擎适用 [MIT 许可证](docs/licenses/GODOT_LICENSE.txt)，另附[第三方声明](docs/licenses/GODOT_COPYRIGHT.txt)。
