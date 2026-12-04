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
- **兼容 f.lux / 夜览**：别的 app 改写 gamma 后，0.1 秒内重新置黑；退出黑屏时恢复原来的色温。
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

## 检测原理

| 远控工具 | 判断依据 | 说明 |
|---|---|---|
| 屏幕共享 / VNC | 本机 VNC 端口上有 `ESTABLISHED` 的 TCP 连接 | 端口从 `/etc/services` 查（服务名 `vnc-server` / `rfb`），和 `com.apple.screensharing` 的做法一致，所以改过的自定义端口也能自动识别；查不到时用 5900。第三方 VNC 服务端如果在自己的设置里改了端口，识别不到 |
| UU远程 | 被控端进程 `UURemote.app/.../UURemoteServer` 有至少 3 个 UDP 套接字和至少 2 条已建立的 TCP 连接，并且连续两次检测都满足 | 在一台机器上实测：被控时 UDP 8–9 个、TCP 5–11 条；空闲时 UDP 0 个、TCP 1 条，但偶尔会短暂冒出 UDP。这是 UU 目前的行为，官方没有公开说明，UU 升级后可能变 |

状态变化会记到 `~/Library/Logs/RemoteCurtain.log`（菜单 →「打开日志…」），方便排查误判。

每 2 秒用 `netstat`、`pgrep`、`lsof` 检测一次，CPU 占用远低于 0.1%。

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
