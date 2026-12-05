# Neovim 配置

面向 Arch Linux / WSL 的个人配置，使用 lazy.nvim、Kanagawa Wave 和 blink.cmp。当前在 Neovim **0.12.4** 验证；配置使用 `vim.lsp.config`、`vim.lsp.enable`、`vim.lsp.inline_completion` 等新接口，不再面向 0.10。

## 安装与依赖

基础工具：Neovim、Git、C 编译器、`curl`、`tar`、`unzip`、`ripgrep`、`fd`、`fzf`。Rust 开发另需 Rust 工具链、Cargo、rustfmt 和 rust-src。

```sh
pacman -S neovim git gcc curl tar unzip ripgrep fd fzf
rustup component add rustfmt rust-src

git clone https://github.com/post7794/nvim-config.git ~/.config/nvim
nvim
```

已有 `~/.config/nvim` 时先备份。首次启动由 lazy.nvim 安装插件；使用 `:Lazy restore` 按 `lazy-lock.json` 恢复锁定版本。语法解析器按需安装，例如 `:TSInstall rust toml markdown lua`。

本仓库保存编辑器配置。以下外部程序、模型凭据、运行状态和诊断日志需要独立安装或保存在本机，不随仓库提交：

| 路径 / 程序 | 用途 |
| --- | --- |
| `/usr/local/bin/rust-analyzer` | 当前 RA 后端的上游程序 |
| `~/.local/bin/rust-lsp-zh` | 中文诊断、悬停和补全文档代理 |
| `~/.local/bin/rust-pilot-lsp` | companion、未保存内容检查、跨目录模块识别；可选 Qwen 内联补全 |
| `~/.config/rust-pilot/companion.json` | companion 的本机配置 |
| `~/.local/bin/ridx` | 仅切换至 ridx 后端时需要 |
| PATH 中的 `win32yank.exe` | WSL 从 Windows 剪贴板粘贴；复制使用 OSC 52 |
| PATH 中的 `nvim-ime.exe` | WSL 下保存/恢复输入法状态，通过 `/init` 调用 |

这里没有自动安装这些自定义 Rust 程序的步骤；单独克隆配置仓库不足以复现完整的汉化和未保存内容检查。其他语言的服务器也需自行安装和配置，当前没有 Mason 自动安装流程。

## Rust 配置

默认后端为 **rust-analyzer**，使用汉化代理。companion 负责未保存内容的检查，RA 的 `checkOnSave` 关闭。插入模式隐藏诊断，退出插入模式后恢复显示；这不等于停止后台检查。

- `:RustLspBackend` 查看当前后端；`:RustLspBackend ra` / `:RustLspBackend ridx` 切换并保存选择。
- `:RustLspPathInfo` 查看跨目录模块识别及 RA 源码目录兼容处理状态。
- `:RustPilotToggle` 或 `<leader>ri` 开关 Qwen 内联补全，默认关闭；选择保存在本机，重启后保留。
- 后端选择：`~/.local/state/rust-pilot/lsp-backend`。
- 内联补全偏好：Neovim state 目录下的 `rust-pilot/inline-enabled`。
- 漏译收集：Neovim state 目录下的 `rust-lsp-zh/untranslated.jsonl`。

`rustaceanvim` 保留为停用配置，Rust 客户端由 `lua/rust_pilot_lsp.lua` 管理。此前依赖 `:RustLsp` 的调试、展开宏等快捷键不再启用。

## 快捷键

Leader 为 **Space**。表中的 `Ctrl+w → c` 表示先按 `Ctrl+w`，松开后再按 `c`。窗口操作在 Normal 模式使用，Insert 模式先按 `Esc`。

### 窗口和缓冲区

| 快捷键 / 命令 | 功能 |
| --- | --- |
| `Ctrl+w → v` / `:vsplit` | 左右分屏 |
| `Ctrl+w → s` / `:split` | 上下分屏 |
| `Ctrl+w → c` / `:close` | 关闭当前分屏；不会关闭最后一个窗口 |
| `Ctrl+w → q` / `:q` | 关闭当前窗口；最后一个窗口会退出 Neovim |
| `Ctrl+w → o` / `:only` | 只保留当前窗口 |
| `Ctrl+w → x` | 与下一个窗口交换位置 |
| `Ctrl+w → H` / `Ctrl+w → L` | 将当前窗口移到最左 / 最右 |
| `Ctrl+h/j/k/l` | 切换到左 / 下 / 上 / 右窗口 |
| `Alt+=` / `Alt+-` | 增大 / 减小窗口高度 |
| `Alt+,` / `Alt+.` | 增大 / 减小窗口宽度 |
| `<leader>bh` / `<leader>bl` | 上一个 / 下一个 Buffer |
| `<leader>bd` | 关闭当前 Buffer |

窗口是显示文件的区域，Buffer 是文件在内存中的内容。关闭分屏和删除 Buffer 是两件事；退出时若有会被丢弃的未保存内容，Neovim 会阻止并提示。

### 编辑、搜索与滚动

| 快捷键 | 模式 | 功能 |
| --- | --- | --- |
| `Ctrl+z` | Normal / Insert | 撤销；Insert 中撤销后继续插入 |
| `Ctrl+Shift+z` | Normal / Insert | 重做；终端需能区分此按键 |
| `u` / `Ctrl+r` | Normal | 原生撤销 / 重做 |
| `Esc` | Normal | 清除 `/` 搜索高亮 |
| `s` | Normal / Visual / Operator-pending | Flash 搜索跳转，仅绑定小写 `s` |
| `PageDown` / `PageUp` | Normal / Visual / Insert | 平滑翻页，250ms；Flash 搜索期间也可使用 |
| `''` | Normal | 平滑返回上次上下文位置 |
| `<leader>ff` / `<leader>fg` | Normal | 查找文件 / 全局文本搜索 |
| `ys` + 动作 + 符号 | Normal | 添加包裹，例如 `ysiw"` |
| `S` + 符号 / `ys` + 符号 | Visual | 包裹选区，例如 `S"` |
| `ds` / `cs` | Normal | 删除 / 替换包裹符号 |
| `Tab` / `Shift+Tab` | Visual | 增加 / 减少缩进并保留选区 |
| `Alt+h/j/k/l` | Normal / Visual | 移动行或选区 |
| `<leader>/` | Normal / Visual | 切换注释 |
| `<leader>gf` | Normal / Visual | 格式化；Rust 使用 rustfmt，保存时也格式化 |
| `<leader>tr` | Normal | 切换相对行号 |

Normal 模式的大写 `S` 保留原生替换整行功能。`yy` 的复制通知已开启。

### 补全、LSP 与 Rust

| 快捷键 | 功能 |
| --- | --- |
| `Tab`（Insert） | 有 Qwen 建议时优先接受，否则接受补全菜单项或跳到下一代码片段位置 |
| `Ctrl+y`（Rust Insert） | 接受补全菜单项 |
| `Ctrl+Space`（Insert） | 打开补全菜单 / 文档 |
| `Ctrl+e`（Insert） | 关闭补全菜单 |
| `Ctrl+k`（Insert） | 切换签名帮助 |
| `K` / `<leader>rh`（Rust） | 悬停文档 |
| `gd` / `gD` / `gr` / `gi` | 定义 / 声明 / 引用 / 实现 |
| `<leader>rn` / `<leader>ca` | 重命名 / 代码操作 |
| `<leader>d` / `[d` / `]d` | 行诊断 / 上一个诊断 / 下一个诊断 |
| `<leader>rr`（Rust） | Cargo 运行菜单：当前目标、检查、运行、测试；多目标时再展开选择 |
| `<leader>ri`（Rust） | Qwen 内联补全开关 |
| `<leader>ro`（Rust） | 打开 Cargo.toml |

录制宏时 blink.cmp 默认暂停补全，状态栏会显示 `录宏 @寄存器 · 补全暂停`。Normal 模式 `q` 加寄存器开始录制，再按 `q` 停止；`@寄存器` 回放，`@@` 重复上次回放。

### Oil、终端和折叠

| 快捷键 | 功能 |
| --- | --- |
| `<leader>e` | 打开 / 切换 Oil 侧边栏 |
| `Enter`（Oil） | 进入目录或在编辑区打开文件 |
| `Ctrl+s`（Oil） | 左右分屏打开文件 |
| `-`（Oil） | 返回上级目录 |
| `q`（Oil） | 关闭侧边栏；只剩 Oil 时恢复可用 Buffer 或空 Buffer |
| `<leader>` + 反引号 | 打开 / 关闭底部终端 |
| `Esc`（Terminal） | 退出终端输入模式 |
| `zC` / `zO` | 关闭 / 打开全部折叠 |
| `zp` | 预览折叠内容，无折叠时显示悬停文档 |

Oil 默认显示隐藏文件并监视外部文件变动。目录编辑未保存时，自动刷新会暂停；删除文件后清理未修改的失效 Buffer，保留 Buffer 中的未保存内容。

## 主要插件

- **blink.cmp / friendly-snippets**：补全、代码片段和文档；Rust 优先展示语义候选。
- **flash.nvim / neoscroll.nvim**：搜索跳转、平滑翻页和上下文跳转。
- **mini.nvim**：配对、包裹、移动和缩进提示。
- **oil.nvim / fzf-lua**：文件管理和模糊搜索。
- **noice.nvim / nvim-notify / fidget.nvim**：消息、通知和 LSP 进度。
- **Kanagawa / lualine / bufferline**：主题、状态栏和 Buffer 标签。
- **nvim-treesitter / rainbow-delimiters / nvim-ufo**：语法高亮、括号着色和折叠。
- **conform.nvim / gitsigns / render-markdown / toggleterm / im-select**：格式化、Git、Markdown、终端和输入法。
- **snacks.nvim**：启动页、大文件处理、快速打开和 Buffer 删除。

具体版本见 `lazy-lock.json`，按键实现以 `lua/` 下配置为准。
