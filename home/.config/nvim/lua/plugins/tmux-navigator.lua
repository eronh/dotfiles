-- Nvim half of vim-tmux-navigator (the tmux half is in ~/.tmux.conf): <C-h>/<C-l>
-- move between nvim windows and, at the edge, on to the next tmux pane.
return {
    "christoomey/vim-tmux-navigator",
    cmd = { "TmuxNavigateLeft", "TmuxNavigateRight", "TmuxNavigateDown", "TmuxNavigateUp" },
    -- The plugin's default mappings would also take <C-j>/<C-k>, the 3-line scroll in keymaps.lua.
    init = function()
        vim.g.tmux_navigator_no_mappings = 1
    end,
    keys = {
        { "<C-h>", "<cmd>TmuxNavigateLeft<cr>", desc = "Focus left window or tmux pane" },
        { "<C-l>", "<cmd>TmuxNavigateRight<cr>", desc = "Focus right window or tmux pane" },
    },
}
