return {
	"folke/noice.nvim",
	event = "VeryLazy",

	dependencies = {
		"rcarriga/nvim-notify",
		"folke/snacks.nvim",
	},

	opts = {
		lsp = {
			-- Blink already owns automatic signature help; keep Noice for manual help.
			signature = {
				auto_open = { enabled = false },
			},
			progress = {
				enabled = false, -- handled by fidget.nvim
			},
			override = {
				["vim.lsp.util.convert_input_to_markdown_lines"] = true,
				["vim.lsp.util.stylize_markdown"] = true,
			},
		},
		presets = {
			bottom_search = true,
			command_palette = true,
			long_message_to_split = true,
		},
		routes = {
			{ filter = { event = "msg_showmode" }, opts = { skip = true } },
		},
	},
}
