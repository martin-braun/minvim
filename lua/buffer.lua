local git = require("utils.git")
local wnd = require("utils.wnd")

-- line numbers
vim.wo.number = true
vim.wo.relativenumber = true

-- scroll behavior
vim.opt.scrolloff = 3
vim.opt.sidescrolloff = 8

-- ghost chars
vim.opt.list = true
vim.opt.listchars = {
    space = ' ',
    tab = '➾ ',
    multispace = '·',
    lead = ' ',
    trail = '•',
    nbsp = '⋯'
}
vim.opt.linebreak = true
vim.opt.showbreak = '↪︎ '

-- cursor
vim.opt.cursorline = true

-- undercurl
vim.cmd([[let &t_Cs = "\e[4:3m"]])
vim.cmd([[let &t_Ce = "\e[4:0m"]])

-- filetype definitions
vim.filetype.add({
    extension = {
        ["code-snippets"] = "json",
        ["code-workspace"] = "json",
        arb = "json",
        bru = "json",
        confd = "sh",
        dockerignore = "gitignore",
        fvmrc = "json",
        initd = "sh",
        log = "log",
        plist = "xml",
        rc = "sh",
        reg = "dosini",
        rsyncignore = "gitignore",
        stglobalignore = "cmacro",
        stignore = "cmacro",
        xaml = "xml",
    },
    filename = {
        PKGBUILD="bash",
        [".SRCINFO"]="text",
        ["playbook.yml"] = "yaml.ansible",
        ["requirements.yml"] = "yaml.ansible",
        ["sxhkdrc"] = "text"
    },
    pattern = {
        ["%.env%..*"] = "sh",
        ["*.md.jinja"] = "markdown",
        ["*\\..*_.*.txt"] = "markdown", -- firenvim filetypes for common domains
        [".*/.openrc/.*/conf.d/.*"] = "sh",
        [".*/.openrc/.*/init.d/.*"] = "sh",
        [".*/ansible/.*%.ya?ml"] = "yaml.ansible",
        [".*/flatpak/overrides/.*"] = "ini",
        [".*/rc/conf.d/.*"] = "sh",
        [".*/rc/init.d/.*"] = "sh",
        ["\\.*.conf.example"] = "conf",
        ["\\.*.ini.example"] = "ini",
        ["\\..*ignore"] = "gitignore",
        ["\\.st.*ignore"] = "cmacro",
    },
})

-- trigger ftplugins on BufEnter as well
vim.api.nvim_create_autocmd("BufEnter", {
    callback = function()
        vim.cmd("doautocmd <nomodeline> FileType")
    end,
})

-- git changed line numbers
if wnd.is_terminal() then
    local ns_git_changes = vim.api.nvim_create_namespace("GitChanges")
    local attached = {}
    local function mark_changed_lines(bufnr, first, last)
        for row = first, last - 1 do
            vim.api.nvim_buf_set_extmark(bufnr, ns_git_changes, row, 0, {
                number_hl_group = "GitChangedLineNr",
            })
        end
    end
    vim.api.nvim_create_autocmd({
        "BufEnter", "BufReadPost", "BufWritePost", "ShellFilterPost",
    }, {
            callback = function(ev)
                local bufnr = ev.buf
                local path = vim.api.nvim_buf_get_name(bufnr)
                vim.api.nvim_buf_clear_namespace(bufnr, ns_git_changes, 0, -1)
                if attached[bufnr] ~= nil then
                    attached[bufnr] = false
                end
                local original = git.get_committed_file_contents(path)
                if original == nil then
                    return
                end
                local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
                local current = table.concat(lines, "\n")
                if vim.api.nvim_buf_get_offset(bufnr, #lines) > #current then
                    current = current .. "\n"
                end
                if original:find("\0", 1, true) or current:find("\0", 1, true) then
                    return
                end
                for _, line in ipairs(git.get_changed_lines(original, current)) do
                    mark_changed_lines(bufnr, line - 1, line)
                end
                if attached[bufnr] == nil then
                    attached[bufnr] = vim.api.nvim_buf_attach(bufnr, false, {
                        on_lines = function(_, buf, _, first, _, last)
                            if attached[buf] and first < last then
                                vim.api.nvim_buf_clear_namespace(buf, ns_git_changes, first, last)
                                mark_changed_lines(buf, first, last)
                            end
                        end,
                        on_detach = function(_, buf)
                            attached[buf] = nil
                        end,
                    }) or nil
                else
                    attached[bufnr] = true
                end
            end,
        })
    -- swap GitChangedLineNr style to GitChangedCursorLineNr on current line
    vim.opt.statuscolumn = "%C%s%{%v:relnum == 0 && &cursorline && " ..
    "!empty(nvim_buf_get_extmarks(0, " .. ns_git_changes ..
    ", [v:lnum - 1, 0], [v:lnum - 1, -1], {'limit': 1}))" ..
    " ? '%#GitChangedCursorLineNr#' : ''%}%l "
end

