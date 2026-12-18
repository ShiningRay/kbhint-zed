# kbhint for Zed

模式感知的快捷键键盘 HUD，为 **Zed** 补齐 kbhint 的体验：常驻一把 ANSI 60% 键盘，
按 Vim 模式（Normal / Insert / Visual / Operator）显示可用按键，按住 Ctrl / Alt / Shift
时切换修饰键层，输入 `d`、`g`、`z` 等前缀后展示下一跳候选，点按键帽可直接执行。

## 为什么不是 Zed 扩展

Zed 的扩展 API（`zed_extension_api`）只允许扩展提供语言、主题、图标主题、片段、
调试器与 MCP server，没有自定义面板、键盘或 WebView 的入口。因此本项目的形态是：

- **一个独立的 macOS HUD 应用**（SwiftUI + AppKit，菜单栏常驻、无 Dock 图标）；
- **Zed 侧的轻量接入文件**（`zed/tasks.json` 与 `zed/keymap.json`），把 HUD 的启动/隐藏
  绑到 Zed 的快捷键上；
- keymap 数据直接读取 **Zed 内置 Vim keymap、默认 keymap 与用户 `keymap.json`**，
  与 Zed 实际的键位保持一致，而不是维护一份会过期的副本。

## 功能

- 常驻键盘面板，键帽状态区分有映射 / 当前按键高亮（按下物理键时，需输入监听权限）。
- Vim 模式层：Normal / Insert / Visual / Replace / Operator-pending；Operator 层按
  当前操作符（`d` / `c` / `y` …）筛选可用动作。
- 修饰键层：按住 Ctrl / Alt / Shift 实时切换；点击底部修饰键帽可"钉住"某层。
- 前缀与和弦：`g`、`z`、`d`、`Ctrl+w` 等；1.2 秒超时复位。
- 三条数据源：Zed 内置 Vim keymap、Zed 默认（macOS）keymap、用户 `keymap.json`；
  冲突时按 用户 > Zed Vim > Zed 默认 排序，并保留同一键帽的其它映射。
- 内置 kbhint 的中文短标签与说明（`data/hints/`），其余动作由 action id 自动转写。
- 悬停键帽显示完整帮助：动作名、按键序列、来源、上下文表达式。
- 点按键帽执行：向 Zed 重放按键（需要辅助功能权限），点击前缀键则展开下一跳。
- 键盘布局沿用 kbhint 的 ANSI 60% 数据（`data/layouts/ansi60.json`）。

## 要求

- macOS 14 或更新版本。
- Zed（Vim 层需要 Zed 开启 `vim_mode`）。
- 权限：
  - **输入监听（Input Monitoring）**：读取全局按键、实时模式推断与按键高亮所需。
  - **辅助功能（Accessibility）**：点按键帽向 Zed 重放按键所需。

## 安装

### 从 GitHub Releases 安装

发布页：<https://github.com/ShiningRay/kbhint-zed/releases>

1. 下载 `kbhint-zed-0.1.0-macos.zip` 与 `.sha256`，校验后解压。
2. 把 `KBHintZed.app` 拖进 `~/Applications`。
3. 首次启动若被 Gatekeeper 拦截（未公证的 Developer ID 应用）：

   ```bash
   xattr -dr com.apple.quarantine ~/Applications/KBHintZed.app
   open ~/Applications/KBHintZed.app
   ```

   或在「系统设置 → 隐私与安全性」里点「仍要打开」。

### 从源码构建

```bash
./scripts/build-app.sh        # 生成 build/KBHintZed.app
./scripts/install.sh          # 安装到 ~/Applications 并启动
./scripts/package.sh          # 生成 dist/ 下的 release zip 与校验和
```

也可以直接 `swift run kbhint-zed` 从终端运行。

发布签名可用环境变量控制：

```bash
SIGN_IDENTITY="Developer ID Application: …" ./scripts/package.sh
```

不设置时使用 ad-hoc 签名。

## 在 Zed 中接入

1. 把 `zed/tasks.json` 合并进工作区的 `.zed/tasks.json`（或 `~/.config/zed/tasks.json`）。
2. 把 `zed/keymap.json` 的绑定合并进 `~/.config/zed/keymap.json`：

   ```json
   {
     "context": "Workspace",
     "bindings": {
       "alt-cmd-k": ["task::Spawn", { "task_name": "kbhint: Toggle HUD" }]
     }
   }
   ```

3. 在 Zed 里按 `alt-cmd-k` 显示/隐藏 HUD；HUD 自身的全局快捷键同样是 `⌥⌘K`。

## 使用

- 顶部 `Off / N / I / V / R` 切换模式；`AUTO` 徽标表示跟随按键流自动推断（beta）。
- 按住修饰键查看对应层；点击修饰键帽钉住该层，再点一次取消。
- 输入前缀键（如 `g`）后，键盘只显示可以继续的下一跳。
- 点击键帽：前缀键展开候选；普通键把对应按键发给当前前台的 Zed。
- 菜单栏键盘图标里可重新载入 keymap、查看权限状态、退出。

## 设置

配置文件：`~/.config/kbhint-zed/config.json`

| 字段 | 默认值 | 说明 |
| --- | --- | --- |
| `autoMode` | `true` | 根据按键流自动推断 Vim 模式（beta） |
| `showOnlyMapped` | `false` | 只显示有映射的键 |
| `opacity` | `0.97` | HUD 不透明度 |
| `windowX` / `windowY` | 自动 | HUD 上次位置（拖动后自动保存） |
| `vimEnabled` | 读取 Zed `vim_mode` | Vim 层开关 |
| `hideWhenZedInactive` | `false` | Zed 不在前台时隐藏 HUD |

## 数据来源与优先级

| 来源 | 文件 | 说明 |
| --- | --- | --- |
| Zed 内置 Vim keymap | `data/keymaps/zed-vim.json` | 取自 zed-industries/zed `assets/keymaps/vim.json` |
| Zed 默认 keymap | `data/keymaps/zed-default-macos.json` | 同上 `default-macos.json` |
| 用户 keymap | `~/.config/zed/keymap.json` | 实时读取 |
| 中文标签 | `data/hints/vim-*.json` | 沿用 kbhint 的策展提示 |

同一键帽上的多条映射按 用户 > Zed Vim > Zed 默认 > 内置提示 排序，其余映射保留在悬停帮助中。

## 隐私

- 键盘监听是**被动**的：不拦截、不吞掉、不改写任何按键。
- 不记录按键内容、不写按键日志、不联网。
- 读取 Zed keymap 仅用于本地显示。
- 点击执行只在你主动点击键帽时向前台应用发送按键。

## 已知限制

- **模式读取是推断而非读取**：Zed 不向外部暴露当前 Vim 模式；自动模式根据按键流
  （`i`/`a`/`o`/`v`/`d`/`Escape` 等）推断，标注为 beta，可在顶部手动切换模式。
- Zed 的 `context` 表达式只做了子集解释：识别 `vim_mode` / `vim_operator`，
  其余条件（面板、菜单等）不求值；只收录全局编辑器与工作区上下文。
- 键盘物理形态固定为 ANSI 60%；字符布局切换（Colemak 等）尚未移植。
- 点按键帽执行与悬停提示需要真实 GUI 环境；自动化测试覆盖到决策层与渲染数据，
  系统权限弹窗必须由用户本人授权。
- 只支持 macOS。

## 开发

```bash
swift test                              # 23 个单元/集成测试
swift run kbhint-zed --dump             # 解析统计与各模式层摘要
swift run kbhint-zed --dump --verbose   # 每个键帽的标签
swift run kbhint-zed --selftest         # 无 GUI 驱动真实输入管线
```

仓库结构：

```
Sources/KBHintCore/     纯逻辑：JSONC、键位语法、context 解析、keymap 装载、提示索引
Sources/kbhint-zed/     AppKit/SwiftUI HUD、全局按键监听、快捷键、点击执行
data/                  Zed keymap 快照、kbhint 提示与布局数据
zed/                   Zed 侧 tasks.json / keymap.json 接入片段
scripts/               打包与安装脚本
```
