<p align="center">
  <strong>简体中文</strong>　·　<a href="README.en.md">English</a>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid.jpg" alt="星轨协议 · Aegis Grid" width="100%">
</h1>

<p align="center">
  <strong>Windows x64</strong> · 单人 · 简体中文 / English · 试玩版 0.8.0
</p>

<p align="center">
  <a href="#下载试玩">下载试玩</a> · <a href="docs/试玩说明.md">飞行手册</a> · <a href="#从源码运行">运行源码</a> · <a href="docs/架构.md">代码导览</a>
</p>

**《星轨协议》** 是一款以惯性飞行为核心的 2D 弹幕射击游戏。 松开推进键，星舰仍会向前滑行。趁这段时间调转舰首，向身后的追兵开火，再用一次漂移把尾迹横在弹幕前。

## 下载试玩

在本仓库的 **Releases** 页面打开最新版本，从 **Assets** 下载 `Aegis-Grid-Windows-x86_64.zip`。解压后运行 **星轨协议.exe**。无需安装 Godot。

第一次飞行建议从标题页的「飞行教程」开始，再到「特技教程」练习完美漂移和连续冲撞。按 <kbd>U</kbd> 可以查看更新日志。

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
| 切换全部声音或仅切换音乐 | <kbd>M</kbd> 或 <kbd>B</kbd> |

标题页和暂停菜单都可以打开 **设置**。首次运行按系统语言选择简体中文或英文。可切换窗口与全屏、选择窗口尺寸、精简动效、分别调整总音量、音乐和音效。右侧可改绑上表中除瞄准和暂停以外的八项操作。选「应用」保存，或按 <kbd>Esc</kbd> 取消。

<details>
<summary>查看设置界面</summary>

![显示、音量和按键设置](docs/images/settings.jpg)

</details>

<details>
<summary>存档、继续航程与旧版进度</summary>

游戏会自动保存。战斗中退出后，从本波开头继续。备份前请退出游戏，复制下列目录里的 `voyage-*` 文件和 `settings.cfg`。

```text
%APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
```

尚无 0.8.0 存档时，按 0.7.1、0.7.0 的顺序尝试读取航程、通关记录和遭遇图鉴。新进度另存，旧版文件保留。

</details>

## 从源码运行

用 **Godot 4.7.1 标准版**导入 [project.godot](project.godot)，等待资源导入完成后按 <kbd>F5</kbd>。工程使用 GL Compatibility 渲染器。主场景是 [Game.tscn](src/app/Game.tscn)。

<details>
<summary>Windows 测试与本地导出</summary>

在 PowerShell 7 中进入项目根目录。将 Godot 控制台程序加入 PATH，或给脚本传入 `-Godot` 和程序的完整路径。导出需要安装同版本的导出模板。

```powershell
# 只检查教程和视觉反馈
./tools/Test-FlightLab.ps1 -Suite Pilot,Visual

# 有图形设备时运行完整回归
./tools/Test-FlightLab.ps1 -Graphics

# 导出、启动检查、打包，默认写入 build/
./tools/Export-FlightLab.ps1

# 带 itch 应用启动清单的 Windows 版本
./tools/Export-FlightLab.ps1 -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) 不带参数时执行无界面回归。[Export-FlightLab.ps1](tools/Export-FlightLab.ps1) 支持用 `-OutputDirectory` 指定输出目录。详见[测试与发布约定](docs/架构.md#测试与发布约定)。

</details>

### 在 GitHub 发布

进入 **Actions → Windows Release → Run workflow**，选择分支，保留默认选项运行。工作流从工程读取版本，测试通过后导出 Windows x64 试玩包，并自动将 ZIP 和 `SHA256SUMS.txt` 发布到 Releases。

- 只想试构建时，取消勾选「发布到 GitHub Releases」，在本次运行的 **Artifacts** 下载产物。
- 新版本可直接推送与工程版本匹配的标签，例如 `v0.8.0`。同一版本需要重新打包时，使用新标签，例如 `v0.8.0+1`。发布不会移动已有标签。

[工作流配置](.github/workflows/release.yml) · [版本与发包说明](docs/架构.md#发布-windows-试玩包)

## 许可

除另有标注的第三方内容外，本项目采用 [GNU 通用公共许可证第 3 版](LICENSE)（`GPL-3.0-only`）。

- Flight Lab CN 是思源黑体 CN Medium 2.005 的重命名子集，适用 [SIL 开放字体许可证](assets/fonts/OFL.txt)。
- Godot 引擎适用 [MIT 许可证](docs/licenses/GODOT_LICENSE.txt)，另附[第三方声明](docs/licenses/GODOT_COPYRIGHT.txt)。
