# MacRemoteCurtain

<img src="Resources/AppIcon.png" width="128" align="right" alt="icon">

[English](README.md) · **简体中文**

**RemoteCurtain** 是一个 macOS 菜单栏小工具：Mac 被远程控制时，它让本机的**物理屏幕**黑屏，坐在电脑旁的人看不到你在做什么，远程那边照常能看到桌面。

它不是远程桌面服务端，而是配合你已经在用的远控工具：

- **macOS 屏幕共享 / VNC**（标准模式和高性能模式都支持）
- **网易UU远程**：免费版的防窥屏保带 logo，这里提供纯黑的替代方案

## 功能

- **自动模式**：检测到远程连接就黑屏，连接断开 6 秒后恢复。
- **两种黑屏方式**：
  - **gamma 置零（默认）**：把每块物理屏的 gamma 表置零。抓屏拿到的是应用 gamma 之前的画面，所以远程端不受影响，也不管远控工具用哪种抓屏接口。
  - **遮罩窗口**：一个全屏黑色窗口，标记为 `sharingType = .none`，遵守这个标记的抓屏接口（如 ScreenCaptureKit）会跳过它。
- **快捷键 ⌃⌥⌘B**：立即退出黑屏，并暂停到这次远程断开为止；再按一次恢复黑屏。
- 支持**多显示器**、插拔显示器、睡眠唤醒。
- **兼容 f.lux / 夜览**：gamma 黑屏期间暂停 f.lux（它每 2 秒重写一次 gamma，不暂停会闪），退出黑屏后恢复；原来的色温也会写回。
- **不需要任何权限**：不需要屏幕录制，也不需要辅助功能。

## 安装

1. 从 [Releases](https://github.com/cxzl25/MacRemoteCurtain/releases) 下载 `RemoteCurtain-x.y.z.dmg`。这是通用版本（Apple Silicon 和 Intel 都能用），需要 macOS 11 及以上。
2. 把 **RemoteCurtain** 拖进「应用程序」。
3. 应用只做了 ad-hoc 签名，没有经过苹果公证（没有付费开发者账号），所以第一次打开会被 Gatekeeper 拦下。右键点应用 →「打开」，或者执行：
   ```bash
   xattr -dr com.apple.quarantine /Applications/RemoteCurtain.app
   ```
4. 可选：在菜单里勾选「开机启动」，默认是关闭的。macOS 的「重新登录时重新打开窗口」不会恢复菜单栏 app，不开这个选项的话，重启后 app 不会自己打开。macOS 13 及以上开启时，系统会弹一条「已添加登录项」通知。只有 app 放在「应用程序」里时才能开启。

可以用 Release 页面上的 SHA-256 校验下载的文件：
```bash
shasum -a 256 RemoteCurtain-x.y.z.dmg
```

## 使用

<img src="docs/images/menubar-icons.png" width="600" alt="菜单栏图标三种状态：未黑屏、黑屏中、已暂停">

菜单栏只显示一个小帘子图标：帘子拉开表示未黑屏，合上表示黑屏中，拉开且中间有暂停符号表示已用快捷键暂停。点开菜单，或者把鼠标停在图标上，能看到是哪种远控触发的。

| 菜单项 | 作用 |
|---|---|
| **模式**：自动 / 立即黑屏 / 关闭 | 什么时候黑屏 |
| **黑屏方式**：gamma 置零 / 遮罩窗口 | 切换后立即生效 |
| **检测**：VNC / 屏幕共享、UU远程 | 单独开关每种检测 |
| **通用**：开机启动 | 默认关闭。macOS 13+ 用 `SMAppService`，不可用时退回 LaunchAgent |
| 关于 RemoteCurtain | 显示版本号，打开本项目的 GitHub 页面 |
| 退出（恢复屏幕） | 恢复屏幕并退出 |

人在电脑前、屏幕是黑的时候，按 **⌃⌥⌘B**。

菜单语言跟随系统，中文或英文。

## 工作原理

两种方式都利用了同一个事实：macOS 里，显示器上的画面和远控软件抓走的画面走的是两条不同的路。RemoteCurtain 只改其中一条，另一条不动。

```
各个 app 的窗口
    │
    ▼
WindowServer 合成器（把所有窗口叠成一帧）
    ├────────► 抓屏：ScreenCaptureKit / 屏幕共享 / UU / 截图
    ▼
帧缓冲
    │
    ▼
显示管线：gamma 查找表  ◄── 方式一把这里置零
    │
    ▼
物理显示器
```

**gamma 置零（默认）**：像素送到显示器之前，显卡会用每块屏自己的 gamma 表把颜色再映射一次，f.lux 和夜览改的也是这张表。RemoteCurtain 把它设成不管输入什么都输出 0，显示器上就是全黑。抓屏取帧发生在 gamma 表**之前**，所以截图里看不到 f.lux 的偏色，远程画面也不受影响，不管远控软件用哪种抓屏接口。RemoteCurtain 置零前会保存原来的表，退出黑屏时写回；别的 app 改写 gamma 后，它会在 0.1 秒内重新置黑。f.lux 每 2 秒重写一次 gamma，每次都会露出一下画面，所以黑屏期间 RemoteCurtain 会暂停 f.lux（`SIGSTOP`），退出黑屏后恢复（`SIGCONT`）；如果 RemoteCurtain 被强杀，下次启动时恢复。其他定时重写 gamma 的调色软件仍可能导致闪烁，遇到时改用遮罩窗口。改 gamma 不会损坏硬件，效果和显示一张全黑图片一样。

**遮罩窗口**：给每块屏建一个无边框的纯黑窗口，层级比系统遮挡层还高（`CGShieldingWindowLevel() + 1`），鼠标点击会穿透，并设置 `sharingType = .none`。合成器会把它画到显示器上，而遵守 `sharingType` 的抓屏接口（比如 ScreenCaptureKit）会把它排除掉。UU远程自带的防窥屏保也是这个原理。

| | gamma 置零 | 遮罩窗口 |
|---|---|---|
| 作用在哪 | 显示管线 | 合成器 |
| 远程画面正常的原因 | 抓屏发生在 gamma 之前 | 抓屏时排除了这个窗口 |
| 是否依赖远控软件 | 否 | 是，它必须遵守 `sharingType` |
| macOS 12 屏幕共享 | ✅ | ❌ |
| DisplayLink 显示器 | ❌ | ✅ |
| f.lux / 夜览 | 都会写 gamma，黑屏期间暂停 f.lux | 不冲突 |
| 背光 | 仍亮着 | 仍亮着 |

屏幕共享开高性能模式时，macOS 推流的是一块虚拟显示器（厂商号 `aapl`），物理屏会离线。两种方式都会跳过虚拟显示器，否则远程画面也会变黑。

app 退出时屏幕会恢复。崩溃或被强制结束也一样：进程退出后，macOS 会撤销它对 gamma 的修改，并删除它的窗口。两种方式都已在 macOS 26 上用 `kill -9` 实测。万一屏幕一直黑着，重新打开 app 选「关闭」，或者注销后重新登录。

## 检测原理

| 远控工具 | 判断依据 | 说明 |
|---|---|---|
| 屏幕共享 / VNC | 本机 VNC 端口上有 `ESTABLISHED` 的 TCP 连接 | 端口从 `/etc/services` 查（服务名 `vnc-server` / `rfb`），和 `com.apple.screensharing` 的做法一致，所以改过的自定义端口也能自动识别；查不到时用 5900。第三方 VNC 服务端如果在自己的设置里改了端口，识别不到 |
| UU远程 | 被控端进程 `UURemoteServer` 持有名为 `UURemote Disable Display Sleep` 的有效 `PreventUserIdleDisplaySleep` 电源断言，或连续两次检测到至少 3 个 UDP 套接字 | UU 4.51 被控和空闲时都可能只有 1 个 UDP 套接字。断开后可能残留的 `Wake Up Display` 不计入判断。UU 未公开说明这些行为，升级后可能变化 |

状态变化会记到 `~/Library/Logs/RemoteCurtain.log`（菜单 →「打开日志…」），方便排查误判。

每 2 秒用 `netstat`、`pgrep` 和 `lsof` 检测一次。开启 UU 检测且被控端进程正在运行时，还会通过 IOKit 检查该进程阻止显示器休眠的请求。读取失败时仍按 UDP 规则判断。

屏幕共享开**高性能模式**时，macOS 推流的是一块虚拟显示器，物理屏会离线。RemoteCurtain 不处理虚拟显示器，因为把它黑掉，远程画面也会跟着变黑。

## 局限

- **只遮住画面**：本机键盘鼠标照常能用，知道 ⌃⌥⌘B 的人也能自己解除黑屏。
- gamma 方式下**背光仍然亮着**：屏幕是黑的，但没有关掉。
- **DisplayLink** 和部分转接器不支持 gamma，这类屏幕请用遮罩窗口方式。
- **遮罩窗口**方式要求抓屏端遵守 `sharingType = .none`。macOS 12 的屏幕共享不遵守，远程画面会变黑，这时请用 gamma 方式。
- **登录界面**：用户登录之前不起作用。
- **测试情况**：macOS 26（Apple Silicon）上测过屏幕共享（标准模式和高性能模式）和 UU远程，两种黑屏方式都可用。macOS 12.7（Intel）上测过屏幕共享，gamma 方式可用，遮罩窗口方式不可用（原因见上一条）。其他 macOS 版本和硬件都没测过，欢迎反馈问题。

## 从源码构建

```bash
scripts/build.sh               # 本机架构，只需 Xcode Command Line Tools，产物在 build/RemoteCurtain.app
scripts/build.sh --universal   # arm64 + x86_64，需要完整 Xcode
scripts/package-dmg.sh         # 打包通用版 .dmg 和 .sha256（带安装窗口布局，通过 AppleScript 控制 Finder）
scripts/package-dmg.sh --native  # 只打本机架构，用来预览安装窗口
```

推送 `v*` 格式的 tag 后，GitHub Actions 会构建通用版 dmg 并发布到 Release。


## 许可证

[MIT](LICENSE)

*网易UU远程是网易的商标。本项目与网易、Apple 均无关联。*
