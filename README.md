<p align="center">
  <h1 align="center">agent-tracker</h1>
  <p align="center">Tmux-aware AI agent 任务追踪器：目标 / 线程 / 待办 分层管理，与 tmux 状态栏和 AI 编程 agent 深度集成。</p>
</p>

<p align="center">
  <img alt="go" src="https://img.shields.io/badge/Go-1.25+-00ADD8" />
  <img alt="platform" src="https://img.shields.io/badge/platform-macOS%20%2F%20Linux-lightgrey" />
  <img alt="tmux" src="https://img.shields.io/badge/tmux-3.3%2B-brightgreen" />
</p>

---

## 目录

- [这是什么？](#这是什么)
- [为什么做这个仓库](#为什么做这个仓库)
- [核心概念](#核心概念)
- [组件架构](#组件架构)
- [功能亮点](#功能亮点)
- [数据存储](#数据存储)
- [依赖](#依赖)
- [安装](#安装)
- [使用](#使用)
- [测试环境](#测试环境)
- [原作者致谢](#原作者致谢)
- [常见问题](#常见问题)

---

## 这是什么？

`agent-tracker` 是一个用 Go 编写的、**感知 tmux 结构的 AI agent 任务追踪器**。它在 tmux 里运行，能自动感知你在哪个 session / 窗口 / pane，把「每个 tmux 窗口正在做什么工作」组织成 **目标（Goal）→ 线程（Thread）→ 待办（Todo）** 三层结构，并驱动 tmux 状态栏实时显示工作状态。

它专门配合 tmux + AI 编程 agent（opencode / claude / codex 等）工作流设计：

- 你在某个 tmux 窗口里让 agent 干活 → agent-tracker 自动记录这个窗口的线程
- 线程名字自动取自你发的第一条消息
- 窗口内的待办、阻塞关系、完成状态一目了然
- agent 任务完成时，如果你不在那个 pane，弹出**系统通知**，点击即可跳回现场

本仓库源自 theniceboy 的开源配置文件，将其中 `agent-tracker` 目录提取为独立可安装、可构建的 Go 项目（详见 [原作者致谢](#原作者致谢)）。

## 为什么做这个仓库

在 theniceboy 的 `.config` 里，`agent-tracker` 是与 tmux 深度耦合的 Go 程序，但没有独立的构建/安装流程。本仓库：

1. **独立成库**：完整 Go module（`cmd/` + `internal/`），可直接 `go build` 或 `./install.sh` 编译
2. **可安装**：`tracker-server` 可注册为 Homebrew 服务（后台守护进程，常驻任务状态）
3. **可引导**：提供 TPM 插件入口（`agent-tracker.tmux`），配合 tmux 仓库即可一键自动安装
4. **开箱即用**：`install.sh` 一条命令编译出全部三个二进制

## 核心概念

| 术语 | 含义 |
|---|---|
| **Goal（目标）** | 可嵌套的容器（分支），如「Ship v2」「Board UX」 |
| **Thread（线程）** | 叶子节点 = 一个 tmux 窗口当前聚焦的工作单元，有名字、状态、阻塞关系、待办清单。**一个窗口一条线程** |
| **Todo（待办）** | 线程下的清单项（"接下来我要做什么"） |
| **Turn（回合）** | 一次 opencode/agent 对话周期的工作记录 |

**线程状态**（由实时状态计算，不持久化）：

| 状态 | 含义 |
|---|---|
| `◷ running` | 当前有 agent 回合在跑 |
| `ready` | 未完成、未阻塞、未运行 |
| `⛔ blocked` | 有 ≥1 个阻塞线程未完成 |
| `✓ done` | 手动标记完成 |
| `planned` | 无窗口的规划线程 |

**线程生命周期**：
- **诞生**：新窗口里开始一次 opencode 回合 → 自动创建草稿线程 `◇ unnamed`
- **命名**：钩子自动用你的**第一条消息**命名草稿
- **提升**：手动 `p` 把草稿提升为正式线程（名字 + 目标 + 可选阻塞）
- **完成**：手动标记 `done`（归档，不删除）
- **删除**：只有**关闭对应的 tmux 窗口**才会删除线程（重命名窗口不会）

## 组件架构

```
┌────────────────────────────────────────────────────┐
│                   tmux (pane / hooks)              │
│  pane-focus-in · pane-died · after-select-window  │
│           │  │  │  通过 CLI 上报事件                │
└───────────▼──▼──▼─────────────────────────────────┘
        ┌────┴────┐   ┌──────────────┐   ┌───────────┐
        │  agent  │◄─►│ tracker-server │◄─►│   UI 订阅  │
        │  (CLI)  │   │   (后台守护)    │   │  (palette)│
        └─────────┘   └──────────────┘   └───────────┘
              │               │
              │         系统通知（terminal-notifier / osascript / notify-send）
              │
        tracker-mcp（MCP server，供 agent 读写任务状态）
```

| 组件 | 二进制 | 作用 |
|---|---|---|
| **agent** | `bin/agent` | 面向 tmux 的命令行工具 + TUI（palette / goal 面板 / todo 编辑器） |
| **tracker-server** | `bin/tracker-server` | 后台守护进程，维护任务状态内存 + 发通知 + 广播状态，常驻（brew 服务） |
| **tracker-mcp** | `bin/tracker-mcp` | MCP（Model Context Protocol）服务器，让 AI agent 直接读写任务状态 |

## 功能亮点

| 亮点 | 说明 |
|---|---|
| 🎯 **目标 / 线程 / 待办** | 分层管理工作流，支持嵌套目标、阻塞依赖 |
| 🤖 **全自动感知** | tmux hooks 自动记录窗口焦点、agent 回合开始/结束，无需手动操作 |
| 📝 **自动命名** | 线程名自动取自会话的第一条用户消息 |
| 🔔 **智能通知** | agent 完成时若你不在该 pane 才通知，点击通知可直接跳回对应 session/窗口/pane |
| 📊 **状态栏联动** | 状态栏显示任务图标（🔔/⏳/❌/❓）与当前 pane 的目标路径 |
| ⌨️ **模糊查找交互** | `Alt-S` 打开 palette，`Alt-R` 目标/线程视图、`Alt-T` 待办，全键盘操作 |
| 🔀 **移动模式** | 可视化重排目标/线程（`m` 进入，幽灵占位预览落点） |
| 💾 **持久化** | 重启后通过 `restore_agent_tracker_mapping.py` 重映射 tmux 窗口 ID（配合 resurrect） |
| 🔌 **MCP 接口** | AI agent 可通过标准 MCP 协议读写任务/待办 |

## 数据存储

| 路径 | 内容 |
|---|---|
| `~/.cache/agent/goals.json` | 目标与线程定义（版本化，可读可改） |
| `~/.config/agent-tracker/run/settings.json` | 运行时设置（如通知开关） |
| `/tmp/agent-tracker.sock`（或 `$XDG_RUNTIME_DIR`） | 守护进程 unix socket |
| `$TMPDIR/agent-tracker.sock`（macOS） | macOS 上 socket 位于系统临时目录 |

> 线程的 `window_id` 只是指针（可存活于 tmux 重启 / resurrect）；`blocked_by` 使用稳定的线程 ID，跨重启不变。

## 依赖

| 依赖 | 用途 |
|---|---|
| `tmux` 3.3+ | 运行环境（hooks、状态栏） |
| `go` 1.25+ | 编译（`go.mod` 声明 `go 1.25.1`，`install.sh` 会启用 auto-toolchain 自动下载） |
| `brew`（macOS） | 注册 `tracker-server` 后台服务（可选，缺省则只编译不装服务） |
| `jq` | 状态栏 / 脚本解析 JSON |
| `fzf` | palette 里的模糊选择器 |

## 安装

### 方式一：TPM 一键安装（推荐，配合 [tmux 配置仓库](https://github.com/BohnChen/tmux)）

在 tmux 配置仓库中已注册本仓库为插件。新机器上：

```bash
git clone https://github.com/BohnChen/tmux.git ~/.config/tmux
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
tmux   # 然后按 C-s M-F12
```

TPM 会克隆本仓库，随后 `agent-tracker.tmux` 引导脚本自动完成：
拷贝到 `~/.config/agent-tracker` → `./install.sh` 编译 → `install_brew_service.sh` 注册服务。

### 方式二：手动安装

```bash
git clone https://github.com/BohnChen/agent-tracker.git ~/.config/agent-tracker
cd ~/.config/agent-tracker

./install.sh                      # 编译 bin/agent、bin/tracker-server、bin/tracker-mcp
./scripts/install_brew_service.sh # 把 tracker-server 注册为 brew 服务并启动
```

> Homebrew 6+ 首次安装可能提示 tap 不受信任，脚本会自动 `brew trust agenttracker/agent-tracker`。

### 重新编译 / 升级

```bash
git -C ~/.config/agent-tracker pull
cd ~/.config/agent-tracker && ./install.sh
./deploy   # 或仅重编译并重启服务
```

## 使用

### CLI 总览

```
agent <start|restore|list|destroy|close|init|config|setup|tmux|tracker|goal|browser|feature|hot-reload>
```

| 子命令 | 说明 |
|---|---|
| `agent tmux` | tmux 集成：`on-focus`（焦点事件）/ `palette`（TUI 面板）/ `right-status` / `work-status`（状态栏）/ `scratch` |
| `agent tracker` | 与守护进程交互：`command <start_task\|finish_task\|update_task\|update_phase\|acknowledge\|delete_task\|notify\|notifications_toggle>` / `state`（查询状态 JSON） |
| `agent goal` | 目标/线程管理：`add-goal` `add-thread` `rename` `rename-current` `set-goal` `set-blocker` `done` `delete-thread` `bind` `unbind` `merge` `promote` `revive` `list` 等 |
| `agent config` | 查看/修改配置：`show` `set-base-branch` `set-default-device` `add-ignore` `remove-ignore` |
| `agent browser` | 浏览器控制（MCP 相关）：`open` `refresh` `close` `screenshot` `logs` `mcp` |

### tmux 集成（配合 tmux 配置仓库）

| 按键 | 功能 |
|---|---|
| `Alt-s` | 打开 agent palette（tmux `display-popup` 弹出） |
| `C-s t` | 重命名当前窗口的线程 |
| `C-s g` | 为当前窗口设置目标（fzf 选择） |
| `C-s b` | 为当前线程设置阻塞线程 |
| `C-s P` | 切换系统通知开关 |
| `Alt+m` | 跳到最近完成通知的 pane |
| `Alt+w` | 监视某个 pane 的 agent 运行 |

### opencode 自动汇报集成

让 opencode 在 tmux 里**自动**向 agent-tracker 汇报回合（开始 → `running` / `⏳`，结束 → 通知）：

```bash
~/.config/agent-tracker/opencode/install.sh
```

脚本会：
1. 把 `opencode/plugins/tracker-notify.ts` 拷到 `~/.config/opencode/plugins/`（opencode 启动时自动加载）
2. 把 `opencode/notify.py` 拷到 `~/.config/codex/notify.py`（macOS 通知 + 点击跳回 tmux pane）
3. 在 `~/.zshrc` 追加 `export OP_TRACKER_NOTIFY=1`（插件开关，配合 `TMUX_PANE` 检测，非 tmux 环境自动禁用）

> 前提：`terminal-notifier`（`brew install terminal-notifier`）与 `tracker-client`（`./install.sh` 已编译）。装完**重启 opencode** 生效。插件调试日志在 `/tmp/tracker-notify-debug.log`。

### Palette 快捷键（`Alt-R` 目标/线程视图）

| 按键 | 功能 |
|---|---|
| `u` / `e` | 光标上 / 下移动 |
| `n` | 跳到父目标 |
| `→` / `t` | 展开 / 折叠线程的待办 |
| `Enter` | 跳转到线程的 tmux 窗口（或绑定当前窗口） |
| `r` | 重命名线程 |
| `g` | 设置目标（fuzzy picker） |
| `b` | 设置阻塞线程 |
| `m` | 进入移动模式（`u`/`e` 移动，`Enter` 确认，`Esc` 取消） |
| `p` | 把草稿线程提升为正式线程 |
| `l` | 切换「已分配 / 未分配」视图 |
| `o` | 更多操作（fuzzy 搜索全部动作） |
| `D` | 上下文删除：目标→级联删除；线程→标记完成 |
| `a` | 给选中线程添加待办 |
| `c` | 切换待办完成状态 |
| `y` | 复制线程/待办标题到剪贴板 |
| `Esc` | 返回 palette 列表 |

## 测试环境

- **macOS**（Apple Silicon / arm64），`tmux 3.5a`，`go 1.23.3`（`install.sh` 自动启用 `GOTOOLCHAIN=auto` 下载 go 1.25.1）
- 通知：macOS 用 `terminal-notifier`（有则优先）否则 `osascript`；Linux 用 `notify-send`
- 原作者为 Linux 环境；项目包含 `test/docker/` 一套 Docker 容器测试（模拟 tmux + 假 agent 驱动的 UI 测试）

## 原作者致谢

本仓库的 `agent-tracker` 源码源自 **theniceboy** 的开源配置文件：

- **原作者**：[theniceboy](https://github.com/theniceboy)
- **原配置文件**：<https://github.com/theniceboy/.config>

theniceboy 的 `.config` 是一套完整的 Linux 桌面工作流（i3、zsh、vim、tmux、agent-tracker 等），其中 `agent-tracker` 目录被本仓库提取、整理为独立可构建的 Go 项目，并补充了构建、服务注册与 TPM 引导安装流程。感谢原作者的开源分享。

## 常见问题

**Q：不装 tracker-server 服务能用吗？**
可以。`bin/agent` 的许多命令依赖守护进程维护的实时任务状态；不启动服务时状态栏的任务图标和通知会失效，但 palette / goal 管理（基于 `goals.json` 文件）仍可用。

**Q：重启后窗口 ID 变了，线程会乱吗？**
不会。`tmux-resurrect` 恢复后，`restore_agent_tracker_mapping.py` 会按 session+窗口名重新映射 `window_id`；阻塞关系用的是稳定线程 ID，天然跨重启。

**Q：线程删不掉？**
设计如此。窗口线程只能通过**关闭其 tmux 窗口**删除；无窗口的 `planned` 线程可通过 `o → delete` 删除。

**Q：能脱离 tmux 用吗？**
技术上 agent CLI 可独立运行，但它的核心价值（焦点感知、状态栏联动、通知跳转）依赖 tmux，强烈建议在 tmux 中使用。

---

<p align="center">
  Made for the tmux × AI-agent workflow · 源码源自 <a href="https://github.com/theniceboy/.config">theniceboy/.config</a>
</p>
