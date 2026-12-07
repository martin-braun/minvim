local git = require("utils.git")

vim.api.nvim_create_user_command(
    'GitChanges',
    function()
        local repo = vim.system({
            "git", "rev-parse", "--show-toplevel",
        }, { text = true }):wait()
        if repo.code ~= 0 then
            print("Not a Git repository")
            return
        end
        local root = repo.stdout:gsub("\n$", "")
        local status = vim.system({
            "git", "-C", root, "status", "--porcelain=v1",
            "--untracked-files=all", "--no-renames", "-z",
        }):wait()
        if status.code ~= 0 then
            print("Unable to retrieve Git changes")
            return
        end
        local files = {}
        for _, entry in ipairs(vim.split(status.stdout, "\0", {
            plain = true, trimempty = true,
        })) do
            files[vim.fs.joinpath(root, entry:sub(4))] = false
        end
        -- include unsaved buffer changes
        for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
            if vim.api.nvim_buf_is_loaded(bufnr) and vim.bo[bufnr].buftype == "" then
                local path = vim.api.nvim_buf_get_name(bufnr)
                if path ~= "" and vim.fs.relpath(root, path)
                    and (files[path] ~= nil or vim.bo[bufnr].modified) then
                    files[path] = bufnr
                end
            end
        end
        -- collect changed hunks
        local items = {}
        local paths = vim.tbl_keys(files)
        table.sort(paths)
        for _, path in ipairs(paths) do
            local bufnr = files[path]
            local current
            local stat = vim.uv.fs_lstat(path)
            if bufnr and not vim.bo[bufnr].binary and (not stat or stat.type == "file") then
                local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
                current = table.concat(lines, "\n")
                if vim.api.nvim_buf_get_offset(bufnr, #lines) > #current then
                    current = current .. "\n"
                end
            elseif stat and stat.type == "file" then
                local file = io.open(path, "rb")
                if file then
                    current = file:read("*a")
                    file:close()
                end
            end
            if current and not current:find("\0", 1, true)
                and vim.fn.isdirectory(vim.fs.dirname(path)) == 1 then
                current = current:gsub("\r\n", "\n")
                local original = git.get_committed_file_contents(path)
                if original ~= nil and not original:find("\0", 1, true) then
                    local lines = vim.split(current, "\n", { plain = true })
                    local hunk
                    for _, line in ipairs(git.get_changed_lines(original, current)) do
                        if hunk and line == hunk.end_lnum + 1 then
                            hunk.end_lnum = line
                        else
                            hunk = {
                                filename = path,
                                lnum = line,
                                end_lnum = line,
                                col = 1,
                                text = vim.trim(lines[line] or ""),
                            }
                            items[#items + 1] = hunk
                        end
                    end
                end
            end
        end
        vim.fn.setqflist({}, " ", {
            title = "GitChanges",
            items = items,
        })
        vim.cmd("cwindow")
        if #items > 0 then
            vim.cmd("cfirst")
        else
            print("No Git line changes")
        end
    end,
    { nargs = 0, desc = 'Navigate Git changes in current repository' }
)

