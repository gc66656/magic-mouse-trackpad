# 妙控鼠标触控板

<img src="docs/media/app-icon.png" width="96" height="96" alt="妙控鼠标触控板应用图标">

[English](README.md) · [下载 v1.25](https://github.com/gc66656/magic-mouse-trackpad/releases/download/v1.25/Magic-Mouse-Trackpad-1.25-macOS.zip)

**v1.25 · 2026-12-28**　首次启动向导会检测鼠标连接、辅助功能权限和输入控制。可保留现有设置或应用作者推荐值。双指短滑支持原生惯性和可选的短行程助力。[更新日志](CHANGELOG.md)

**一个下载包**，适用于 Apple 芯片和 Intel Mac。macOS 14、15 为实验性支持，手势仍需真机验证。macOS 26 及以上保留液态玻璃。

把苹果妙控鼠标当作一块小触控板。鼠标可以留在桌面原地，用表面触控移动光标、滚动、缩放、旋转和拖拽。

![手势演示动图。左侧双指同向滑动平移画布；右侧单指轻点并抬起，再落指滑动拖拽。](docs/media/trackpad-gestures.gif)

**左侧**双指同向滑动，在支持的设计软件中平移画布。**右侧**单指轻点并抬起，再落指滑动拖拽，最后抬指松开。

**双指轻点右键。** 两指同时轻点鼠标表面，抬起后弹出右键菜单。

![双指轻点后弹出右键菜单的示意动图。](docs/media/two-finger-right-click.gif)

**三指系统手势。** 左侧演示桌面跟随手指滑动，以及抬手前往回滑取消切换。右侧演示拇指加两指捏合打开 App 列表、张开显示桌面。详见[开发日志](CHANGELOG.md)。

![三指横扫切换桌面、回滑取消，以及捏合和张开的示意动图。](docs/media/three-finger-system-gestures.gif)

**三指上下滑。** 左侧从上滑打开调度中心开始，右侧从下滑查看当前 App 的窗口开始。三指保持接触即可反向继续，捏合与张开也可以连续做。

![三指上下滑动示意 / Three-finger vertical swipe animation](docs/media/three-finger-vertical-gestures.gif)

## 和上游版本的区别

上游已经支持用触摸移动光标，也会在双指手势中放行 Magic Mouse 的原生滚动事件。Magic Mouse Trackpad 在此基础上加入了明确的单指双击识别和轻点拖拽，并改进了连续横纵滚动，保留 macOS 发出的位移，再根据触点位置补足缺失方向的位移。支持这种输入的设计软件可以用它自由平移画布，包括斜向移动。 [mori0818 的 Magic Mouse Toolkit](https://github.com/mori0818/magic-mouse-toolkit)

- **双指滚动和画布平移。** 双指轻滑即可连续横纵滚动，带惯性，无需停顿或按下鼠标。支持这类输入的设计软件可以用同一手势平移画布。
- **单指轻点拖拽。** 轻点一次，再落指滑动即可拖拽，抬指松开。选取文字或拖动对象时，鼠标可以一直放在桌上。
- **针对鼠标表面优化触摸输入。** 光标随滑动速度调整响应。滚动会过滤小抖动、累积慢滑位移，短暂少报一指时也能继续。

## 安装

1. [下载 v1.25](https://github.com/gc66656/magic-mouse-trackpad/releases/download/v1.25/Magic-Mouse-Trackpad-1.25-macOS.zip)，退出旧版并解压。
2. 将 **Magic Mouse Trackpad.app** 移到「应用程序」并打开。公开下载使用临时签名，未经过 Apple 公证。如果 macOS 拦截，请确认下载来源后到「系统设置 → 隐私与安全性」选择「仍要打开」，也可以自行从源码构建。
3. 按「鼠标设置向导」开启辅助功能，确认三项检测就绪，再选择保留当前设置或应用作者推荐设置。推荐值也会修改系统鼠标偏好。

需要苹果妙控鼠标。界面支持简体中文、日语和英语。

## 手势

| 操作 | 功能 |
| --- | --- |
| 单指滑动或轻点 | 移动光标或左键单击 |
| 连续轻点两次，两次都抬起 | 左键双击 |
| 轻点一次，第二次落指并保持 | 按住左键，滑动手指或移动鼠标本体来拖拽，抬手释放 |
| 双指轻点 | 右键 |
| 双指同向滑动 | 连续横纵滚动，支持惯性 |
| 双指捏合、张开或转动 | 在支持的应用中缩放或旋转 |

手指接管拖拽时，应用会临时断开鼠标本体与系统光标的直接联动，手指停止滑动或抬起时恢复。双指手势在一次操作中只选择一种动作。缩放和旋转依赖 macOS 私有手势字段，实际支持情况随应用和系统版本而异。

## 从源码构建

需要 Xcode 或包含 macOS 26 或更新 SDK 的 Command Line Tools。

```sh
./build.sh
open "build/Magic Mouse Toolkit.app"
```

如果 Command Line Tools 默认使用 macOS 27 SDK 且缺少 SwiftUI 宏插件，可以指定本机已安装的 SDK：`SDKROOT="$(xcrun --sdk macosx26.5 --show-sdk-path)" ./build.sh`。可通过 `SIGN_ID` 为自己的构建指定签名身份。

## 许可证与致谢

本项目遵循 GPL-3.0-only，基于 mori0818 的 [Magic Mouse Toolkit](https://github.com/mori0818/magic-mouse-toolkit)。详见[许可证](LICENSE)和[第三方声明](THIRD_PARTY_NOTICES.md)。
