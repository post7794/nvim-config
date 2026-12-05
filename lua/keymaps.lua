local keymap = vim.keymap.set

-- Setup Keymaps Neovim --

-- Set leader
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Relativenumber toggle
keymap("n", "<leader>tr", "<Cmd>set relativenumber!<CR>", { desc = "Toggle Relativenumber", silent = true })

-- General clear highlights
keymap("n", "<Esc>", "<Cmd>nohlsearch<CR>", { desc = "Clear Search Highlights", silent = true })

-- Undo from Normal/Insert; end the current insert undo block first.
keymap("n", "<C-z>", "u", { desc = "Undo", silent = true })
keymap("i", "<C-z>", "<C-g>u<C-o>u", { desc = "Undo (stay in Insert)", silent = true })

-- Redo; keep Ctrl-Y available for accepting the Rust completion menu.
keymap("n", "<C-S-z>", "<C-r>", { desc = "Redo", silent = true })
keymap("i", "<C-S-z>", "<C-g>u<C-o><C-r>", { desc = "Redo (stay in Insert)", silent = true })

-- Exit terminal mode
keymap("t", "<Esc>", [[<C-\><C-n>]], { desc = "Exit Terminal Mode" })

-- Resize pane
keymap("n", "<A-=>", "<C-w>+", { desc = "Make Window Taller" })
keymap("n", "<A-->", "<C-w>-", { desc = "Make Window Shorter" })
keymap("n", "<A-,>", "<C-w>>", { desc = "Make Window Wider" })
keymap("n", "<A-.>", "<C-w><", { desc = "Make Window Narrower" })

-- Move on pane
keymap("n", "<C-K>", "<C-w>k", { desc = "Move To Upper Pane" })
keymap("n", "<C-J>", "<C-w>j", { desc = "Move To Bottom Pane" })
keymap("n", "<C-H>", "<C-w>h", { desc = "Move To Left Pane" })
keymap("n", "<C-L>", "<C-w>l", { desc = "Move To Right Pane" })

-- Buffer navigation
keymap("n", "<leader>bh", "<Cmd>BufferLineCyclePrev<CR>", { desc = "Previous Buffer", silent = true })
keymap("n", "<leader>bl", "<Cmd>BufferLineCycleNext<CR>", { desc = "Next Buffer", silent = true })
keymap("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete Buffer", silent = true })

-- Indentation (Visual only, so Normal <Tab>/<C-i> jump-forward still works)
keymap("v", "<Tab>", ">gv", { desc = "Indent Selection" })
keymap("v", "<S-Tab>", "<gv", { desc = "Unindent Selection" })

-- Built-in commenting shortcut
keymap("n", "<leader>/", "gcc", { remap = true, desc = "Toggle Comment" })
keymap("v", "<leader>/", "gc", { remap = true, desc = "Toggle Comment" })
