<div align="center">

# AuraNotch · 流光岛 🏝️

**专为 MacBook 刘海屏与外接显示器打造的原生效率工作站**

[![CI](https://github.com/wushaonan/AuraNotch/actions/workflows/ci.yml/badge.svg)](https://github.com/wushaonan/AuraNotch/actions/workflows/ci.yml)
[![macOS 14.0+](https://img.shields.io/badge/macOS-14.0%2B-blue?logo=apple&style=flat-square)](https://apple.com/macos)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&style=flat-square)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wushaonan/AuraNotch?style=flat-square&color=orange)](https://github.com/wushaonan/AuraNotch/releases)

[English](README.md) | 简体中文

*结合「灵动岛交互 + 心流番茄钟 + 实时歌词同步 + 极速暂存箱 + AI 灵动智脑」，极致原生，丝滑灵动。*

<br />

<img src="docs/screenshots/01-notch-cockpit.png" alt="AuraNotch 展开态灵动方舱" width="900" />

</div>

---

## 🖼️ 界面预览

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/02-todo-pomodoro.png" alt="流光番茄钟与待办联动" />
      <p align="center"><b>流光番茄钟 &amp; 待办心流联动</b><br />一键锁定待办开启专注，实时倒计时与状态流转</p>
    </td>
    <td width="50%">
      <img src="docs/screenshots/03-music-lyrics.png" alt="实时流光声域与歌词同步" />
      <p align="center"><b>实时流光声域 &amp; 歌词同步</b><br />联动 Apple Music / Spotify，支持多时间戳 LRC 与 4 款白噪音</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/04-ai-capsule.png" alt="AI 灵动智脑悬浮胶囊" />
      <p align="center"><b>AI 灵动智脑悬浮胶囊（<code>Option + 1</code>）</b><br />全局随时唤出，支持 DeepSeek、Qwen、Claude 及自定义端点</p>
    </td>
    <td width="50%">
      <img src="docs/screenshots/05-studio-console.png" alt="AuraNotch 主控制台" />
      <p align="center"><b>AuraNotch Studio 主控制台</b><br />自定义刘海形态、液态玻璃材质、多屏适配与健康提醒</p>
    </td>
  </tr>
</table>

---

## 📥 下载安装

### 方式一：Homebrew 一行安装（开发者推荐）

```bash
brew install --cask wushaonan/tap/auranotch
# 如需跳过首次未公证提示：
brew install --cask --no-quarantine wushaonan/tap/auranotch
```

后续升级只需 `brew upgrade --cask auranotch`。

### 方式二：GitHub Releases 直接下载

可以直接从 [GitHub Releases](https://github.com/wushaonan/AuraNotch/releases/latest) 下载最新版本：

- 💿 **DMG 镜像（推荐）**：下载 `AuraNotch-v*.dmg`，双击后将 **AuraNotch** 拖入 **Applications** 即可使用
- 📦 **ZIP 压缩包**：下载 `AuraNotch-v*-macOS.zip`，解压后拖入应用程序目录即可运行
- 🔐 每个版本均附带 `SHA256SUMS.txt` 校验文件

> 💡 **首次打开提示「无法打开 / 未知开发者」？**
> 因为本项目为开源免费发布，未加入每年 $99 的商业公证。遇到提示时：
> - **方式一**：在访达「应用程序」中，**按住 Control 键（或右键）点击 AuraNotch 图标**，选择 **「打开」** 并在弹窗中点 **「仍然打开」** 即可。
> - **方式二**：在终端运行：`xattr -cr /Applications/AuraNotch.app`

---

## ✨ 核心特性矩阵

### 1. 🏝️ 物理刘海硬件级避让 & 双翼对称布局
- **零遮挡设计**：针对 14" / 16" MacBook Pro 物理摄像头（约 188pt 硬件外框）建立绝对安全区，标签与操作栏完全位于硬件下方，双翼信息向外展开；
- **多屏原生适配**：外接非刘海显示器自动切换为悬浮灵动胶囊或极简顶栏，不刺穿系统菜单栏；
- **多种流光材质**：纯黑 OLED 隐身、macOS 原生液态玻璃（Liquid Glass）、冰晶毛玻璃、流光呼吸霓虹与透明 HUD。

### 2. 🍅 流光番茄钟 & 待办心流联动
- **双向联动**：一键锁定待办事项并开启 25 分钟倒计时；
- **视觉反馈**：锁定任务整行微光高亮，实时火焰倒计时徽标，状态自动流转为「进行中」；
- **灵动通告**：启动与完成时毫秒级弹出灵动岛顶部通知横幅并播放提示音。

### 3. 🎵 实时流光声域 & 歌词同步
- **播放源支持**：无缝读取 Apple Music & Spotify 实时播放状态；
- **精准 LRC 歌词引擎**：支持标准与同行多时间戳副歌 LRC 解析（如 `[00:10.50][01:02.00]`），支持紧凑态刘海右翼滚动与桌面漂浮歌词弹幕；
- **内置环境白噪音**：夜雨霓虹、星际脉动、深海潮汐、暖冬书馆 4 款离线高保真合成声场。

### 4. 📋 灵感方舱 & 显式日期打卡日历
- **日历心流打卡**：支持日/周/月三视图，显式标注公历日期与专注热力分布；
- **临时灵感速记**：高对比度描边速记框，6 色主题调色盘，支持一键复制与大窗展开专注编辑。

### 5. 📦 文件暂存箱、原生 AirDrop 与隐私剪贴板历史
- 拖拽文件靠近顶部刘海自动展开暂存区，内置原生 **AirDrop 投放区**、批量图片压缩转换（JPEG / PNG / TIFF）与沙盒 ZIP 归档；
- **隐私感知剪贴板历史**：自动跳过密码管理器敏感内容，支持搜索、置顶、纯文本复制与一键发送给 AI。

### 6. 🤖 AI 灵动智脑胶囊 (`Option + 1`) & OpenCode 本地 CLI 桥接
- **真实多轮流式对话**：基于 Carbon 全局热键（免辅助功能权限），支持多轮上下文与 **SSE 实时流式输出**，支持 DeepSeek、Qwen、GLM、豆包或任意 OpenAI 兼容端点；
- **真实多模态视觉分析**：拖入图片自动缩放压缩并以标准 Base64 `image_url` 发送给视觉大模型；
- **OpenCode 本地 CLI 桥接**：自动识别本机 `opencode`，流式渲染会话、附带文件上下文并动态拉取按厂商分组的模型列表；
- **模型驱动结构化 Agent & Keychain 安全托管**：API Key 与 OAuth 凭证均仅加密存于 **macOS Keychain**。

### 7. ⚡ 滴答清单同步、会议倒计时、系统 HUD、自动更新提醒 & 开发者 Live Activity 桥
- **滴答清单 / TickTick 双向同步**：支持中国区/国际区、本地 OAuth2 回调授权与 Keychain 托管，任务增删改双向同步；
- **企微 ICS & 系统日历会议**：自动提取腾讯会议/企微/飞书/Zoom 链接，方舱倒计时、一键入会及会前 5 分钟提醒；
- **音量/亮度刘海 HUD、蓝牙弹窗 & 内置更新提醒**：调节音量/亮度展示动态进度条，AirPods/蓝牙连接弹窗，启动自动检查 GitHub Releases 新版本（支持一键跳转与手动关闭）；
- **开发者与 AI Agent 实时灵动桥（`auranotch://` + `auranotch-cli`）**：零依赖可编程 Live Activity 协议，专为构建流水线与 **Codex CLI / Claude Code** 打造：

```bash
# 一键包装任意编译、测试或 AI 代理命令，在刘海实时展示运行进度与成功/失败结果
./Scripts/auranotch-cli run --title "Swift Test Suite" -- swift test --disable-sandbox

# 向 MacBook 刘海推送 0~100% 或 LIVE 实时进度条
./Scripts/auranotch-cli progress codex "Codex Agent Refactor" 65 "Updating unit tests..." running

# 从终端 / Raycast / 快捷指令触发灵动通知或番茄专注
./Scripts/auranotch-cli notify "发布完成" "v1.1.0 已上线 GitHub Releases" "#10B981" "checkmark.seal.fill"
./Scripts/auranotch-cli pomodoro start 25 "Review PR #4"
```

---

## ⌨️ 全局快捷键

| 快捷键 | 功能说明 |
| :--- | :--- |
| **`Option + ~`** | 一键展开 / 收起顶部刘海效率岛 |
| **`Option + 1`** | 随时呼出 / 隐藏桌面 AI 悬浮搜索胶囊 |
| **鼠标悬停刘海** | 丝滑展开效率岛（支持防抖延迟自定义） |

---

## 🛠️ 本地编译与运行

**环境要求**：macOS 14.0+（Sonoma / Sequoia）、Xcode 16+ / Swift 5.10+（推荐 Swift 6）。

```bash
# 1. 克隆代码仓库
git clone https://github.com/wushaonan/AuraNotch.git
cd AuraNotch

# 2. 运行自动化单元测试 (AuraNotchCoreTests)
swift test --disable-sandbox

# 3. 编译并打包原生 .app
./Scripts/build_app.sh

# 4. 启动应用
open build/AuraNotch.app
```

---

## 🤝 参与贡献与社区

欢迎提交 Issue、Pull Request 或在 [GitHub Discussions](https://github.com/wushaonan/AuraNotch/discussions) 交流想法！

- 贡献流程与架构说明见 [CONTRIBUTING.md](CONTRIBUTING.md)
- 安全漏洞请遵循 [SECURITY.md](SECURITY.md) 私密上报
- 变更记录见 [CHANGELOG.md](CHANGELOG.md)

---

## 📄 开源许可证

本项目基于 [MIT License](LICENSE) 开源。
