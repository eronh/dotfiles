return {
    "folke/persistence.nvim",
    enabled = false,
    event = "BufReadPre",
    opts = {},
    keys = {
        {
            "<leader>qs",
            function()
                require("persistence").load()
            end,
            desc = "Restore session for cwd",
        },
        {
            "<leader>ql",
            function()
                require("persistence").load({ last = true })
            end,
            desc = "Restore last session",
        },
        {
            "<leader>qd",
            function()
                require("persistence").stop()
            end,
            desc = "Stop saving the current session",
        },
    },
    init = function()
        -- persistence only restores on demand. Keep the old behaviour of `nvim` and
        -- `nvim <dir>` picking the cwd session back up; a file argument means a quick
        -- edit and is left alone.
        vim.api.nvim_create_autocmd("VimEnter", {
            group = vim.api.nvim_create_augroup("persistence-autoload", { clear = true }),
            nested = true,
            callback = function()
                if vim.g.started_with_stdin or vim.fn.argc() > 1 then
                    return
                end
                local arg = vim.fn.argv(0)
                if arg ~= "" and vim.fn.isdirectory(arg) == 0 then
                    return
                end

                vim.cmd("%argdel")
                require("persistence").load()
            end,
        })

        vim.api.nvim_create_autocmd("User", {
            pattern = "PersistenceLoadPost",
            group = vim.api.nvim_create_augroup("persistence-neotree", { clear = true }),
            callback = function()
                require("neo-tree.command").execute({ action = "show", source = "filesystem" })
            end,
        })
    end,
}
