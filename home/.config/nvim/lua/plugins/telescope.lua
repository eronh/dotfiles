-- Telescope is the picker for this config. snacks.picker is explicitly disabled
-- in snacks.lua so the two don't both claim vim.ui.select and the same keys.

-- File and text searches don't respect .gitignore, so git-ignored files that
-- matter (.env, local config) are found; the generated/vendored dirs listed in
-- rg-ignore are excluded instead. "All files" mode drops every ignore rule,
-- keeping only .git out. `grepprg` in config/options.lua uses the same flags.
local rg_ignore = vim.fn.stdpath("config") .. "/rg-ignore"

local function rg_args(all)
    if all then
        return { "--hidden", "--no-ignore", "--glob=!.git" }
    end
    return { "--hidden", "--no-ignore-vcs", "--glob=!.git", "--ignore-file=" .. rg_ignore }
end

return {
    "nvim-telescope/telescope.nvim",
    event = "VimEnter",
    dependencies = {
        "nvim-lua/plenary.nvim",
        "jonarrien/telescope-cmdline.nvim",
        {
            "nvim-telescope/telescope-fzf-native.nvim",
            -- `build` runs when the plugin is installed/updated, not on startup.
            build = "make",
            cond = function()
                return vim.fn.executable("make") == 1
            end,
        },
        { "nvim-telescope/telescope-ui-select.nvim" },
    },
    keys = {
        { "Q", "<cmd>Telescope cmdline<cr>", desc = "Cmdline" },
    },
    config = function()
        local builtin = require("telescope.builtin")
        local actions = require("telescope.actions")
        local action_state = require("telescope.actions.state")

        -- The pickers that take the rg filter, and how each passes it to rg.
        local function filter_opts(kind, all)
            if kind == "find_files" then
                return { find_command = vim.list_extend({ "rg", "--files" }, rg_args(all)) }
            end
            return { additional_args = rg_args(all) }
        end

        local search_all -- defined below; it and the toggle reopen each other

        -- <M-i> reopens the picker in the other mode, keeping the typed prompt.
        local function toggle_ignored(kind, all)
            return function(_, map)
                map({ "i", "n" }, "<M-i>", function(prompt_bufnr)
                    local prompt = action_state.get_current_line()
                    actions.close(prompt_bufnr)
                    if all then
                        builtin[kind]({ default_text = prompt })
                    else
                        search_all(kind, { default_text = prompt })
                    end
                end, { desc = all and "Hide ignored files" or "Show ignored files" })
                return true
            end
        end

        -- The setup below makes filtered mode the default for these pickers, so
        -- `:Telescope live_grep` etc. get it too. The `attach_mappings` here runs
        -- after that default's, so its <M-i> (back to filtered) is the one bound.
        search_all = function(kind, opts)
            local title = ({ find_files = "Find Files", live_grep = "Live Grep" })[kind]
                or ("Find Word (%s)"):format(vim.fn.expand("<cword>"))
            builtin[kind](vim.tbl_extend("force", filter_opts(kind, true), {
                prompt_title = title .. " — all files",
                attach_mappings = toggle_ignored(kind, true),
            }, opts or {}))
        end

        local function filtered(kind)
            return vim.tbl_extend("force", filter_opts(kind, false), {
                attach_mappings = toggle_ignored(kind, false),
            })
        end

        -- Inside any picker, <c-/> (insert) or ? (normal) lists its mappings.
        require("telescope").setup({
            defaults = {
                sorting_strategy = "ascending",
                layout_config = {
                    prompt_position = "top",
                },
                -- mappings = {
                --   i = { ['<c-enter>'] = 'to_fuzzy_refine' },
                -- },
            },
            pickers = {
                buffers = {
                    -- false: hide unloaded buffers (e.g. restored by a session but never
                    -- opened), matching the Open Editors sidebar.
                    show_all_buffers = false,
                    sort_mru = true,
                },
                find_files = filtered("find_files"),
                live_grep = filtered("live_grep"),
                grep_string = filtered("grep_string"),
            },
            extensions = {
                ["ui-select"] = {
                    require("telescope.themes").get_dropdown(),
                },
                -- Off: persisted.nvim is not installed; neovim-session-manager
                -- handles sessions.
                -- persisted = {
                --     layout_config = { width = 0.55, height = 0.55 },
                -- },
            },
        })

        -- All extension loads are pcall'd: noice is VeryLazy and so may not have
        -- loaded yet at VimEnter, and fzf needs a successful `make`.
        for _, ext in ipairs({ "fzf", "ui-select", "cmdline", "noice" }) do
            pcall(require("telescope").load_extension, ext)
        end

        -- Keymaps. See `:help telescope.builtin`
        local map = function(keys, func, desc)
            vim.keymap.set("n", keys, func, { desc = desc })
        end

        map("<leader>ff", builtin.find_files, "[F]ind [F]iles")
        map("<leader>sh", builtin.help_tags, "[S]earch [H]elp")
        map("<leader>sk", builtin.keymaps, "[S]earch [K]eymaps")
        map("<leader>ss", builtin.builtin, "[S]earch [S]elect Telescope")
        map("<leader>sw", builtin.grep_string, "[S]earch current [W]ord")
        map("<leader>sd", builtin.diagnostics, "[S]earch [D]iagnostics")
        map("<leader>sr", builtin.resume, "[S]earch [R]esume")
        map("<leader>s.", builtin.oldfiles, '[S]earch Recent Files ("." for repeat)')
        map("<leader>sg", builtin.live_grep, "[S]earch by [G]rep")

        -- Same searches including ignored files (node_modules, dist, ...).
        map("<leader>fF", function()
            search_all("find_files")
        end, "[F]ind [F]iles (all)")
        map("<leader>sG", function()
            search_all("live_grep")
        end, "[S]earch by [G]rep (all)")
        map("<leader>sW", function()
            search_all("grep_string")
        end, "[S]earch current [W]ord (all)")

        -- Open editors (loaded buffers, most recent first), then a "Recent files"
        -- section. Typing filters both lists; the section header drops out then.
        local function open_editors_and_recent()
            local make_entry = require("telescope.make_entry")
            local conf = require("telescope.config").values

            local cur, alt = vim.fn.bufnr("%"), vim.fn.bufnr("#")
            local opts = { bufnr_width = #tostring(vim.fn.bufnr("$")) }
            local buf_entry = make_entry.gen_from_buffer(opts)
            local file_entry = make_entry.gen_from_file(opts)
            local results, seen, closed = {}, {}, {}

            local infos = vim.fn.getbufinfo()
            table.sort(infos, function(a, b)
                return a.lastused > b.lastused
            end)
            for _, info in ipairs(infos) do
                if info.listed == 1 and info.loaded == 1 then
                    seen[info.name] = true
                    local flag = info.bufnr == cur and "%" or info.bufnr == alt and "#" or " "
                    table.insert(results, buf_entry({ bufnr = info.bufnr, flag = flag, info = info }))
                elseif info.lastused > 0 and vim.bo[info.bufnr].buftype == "" then
                    -- Closed this session: v:oldfiles only picks these up on exit.
                    table.insert(closed, info.name)
                end
            end

            local recent = {}
            for _, file in ipairs(vim.list_extend(closed, vim.v.oldfiles)) do
                if not seen[file] and vim.fn.filereadable(file) == 1 then
                    seen[file] = true
                    table.insert(recent, file_entry(file))
                end
            end
            if #recent > 0 then
                local title = "── Recent files ──"
                table.insert(results, {
                    header = true,
                    value = title,
                    ordinal = "", -- matches nothing, so typing hides it
                    display = function()
                        return title, { { { 0, #title }, "TelescopeResultsComment" } }
                    end,
                })
                vim.list_extend(results, recent)
            end

            require("telescope.pickers")
                .new(opts, {
                    prompt_title = "Open Editors",
                    finder = require("telescope.finders").new_table({
                        results = results,
                        entry_maker = function(e)
                            return e
                        end,
                    }),
                    previewer = conf.grep_previewer(opts),
                    sorter = conf.generic_sorter(opts),
                    attach_mappings = function(_, map_key)
                        actions.select_default:replace_if(function()
                            return action_state.get_selected_entry().header
                        end, function() end)
                        -- Close buffer, as in the stock buffers picker; recent files have none.
                        map_key({ "i", "n" }, "<M-d>", function(prompt_bufnr)
                            if action_state.get_selected_entry().bufnr then
                                actions.delete_buffer(prompt_bufnr)
                            end
                        end)
                        return true
                    end,
                })
                :find()
        end

        map("<space><space>", open_editors_and_recent, "[ ] Open editors and recent files")

        map("<leader>/", function()
            builtin.current_buffer_fuzzy_find(require("telescope.themes").get_dropdown({
                winblend = 10,
                previewer = false,
            }))
        end, "[/] Fuzzily search in current buffer")

        map("<leader>s/", function()
            builtin.live_grep({
                grep_open_files = true,
                prompt_title = "Live Grep in Open Files",
            })
        end, "[S]earch [/] in Open Files")
    end,
}
