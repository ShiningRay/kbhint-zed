# 验收记录

Date: 2026-12-18 · macOS 26 · Zed 已安装（`/Applications/Zed.app`）

## 已验证

| 项目 | 方式 | 结果 |
| --- | --- | --- |
| Zed keymap 解析 | `swift run kbhint-zed --dump` | 默认 keymap 361 条、Vim keymap 445 条、内置提示 189 条 |
| context 分类 | 单元测试 `ContextParserTests` | `vim_mode == insert` → Insert；`VimControl` → Normal/Visual/Operator；`vim_operator == d` → Operator；Helix 层被跳过 |
| JSONC 读取 | 单元测试 `JSONCTests` | 注释、尾逗号、字符串内 `//` 均正确 |
| 键位语法 | 单元测试 `KeySyntaxTests` | `ctrl-alt-k`、`shift-o`→`O`、`shift-4`→`$`、`<C-d>`、`<Esc>`、`<BS>`、`<CR>` |
| 提示索引 | 单元测试 `HintIndexTests` | 普通层、修饰键层、前缀层、用户映射优先 |
| 模式推断 | 单元测试 + `--selftest` | `i`→Insert、`Esc`→Normal、`d`→Operator、动作完成回 Normal |
| 输入管线 | `--selftest`（无 GUI） | 18 项检查全部通过，连续 12 次稳定 |
| HUD 渲染 | AX 树读取运行中的 `.app` | 键帽显示 左移/下一词/复制/搜索/行首 等标签，模式徽标与统计正常 |
| .app 打包 | `scripts/build-app.sh` | `build/KBHintZed.app` 可启动，浮窗 880×336 |

## 未验证（需要用户在 GUI 中授权/确认）

| 项目 | 原因 |
| --- | --- |
| 全局按键监听、实时修饰键层 | 需要向应用授予「输入监听」权限，只能由用户确认 |
| 点按键帽向 Zed 重放按键 | 需要「辅助功能」权限；本会话的自动化环境未获授权 |
| 悬停提示的实际显示 | 需要真实鼠标悬停 |
| Zed 内 Vim 模式与 HUD 的一致性 | 模式为推断，需人工对照 Zed 状态栏 |
