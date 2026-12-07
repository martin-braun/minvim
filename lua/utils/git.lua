local M = {}

M.get_ignored_files = function(pwd)
    local result = vim.system({
        "git", "-C", pwd or ".", "ls-files",
        "--others", "--ignored", "--exclude-standard", "--directory", "-z",
    }):wait()
    if result.code == 0 then
        return vim.split(result.stdout, "\0", { plain = true, trimempty = true })
    end
    return {}
end

M.get_committed_file_contents = function(path)
    local dir = vim.fs.dirname(path)
    local file = vim.fs.basename(path)
    local head = vim.system({
        "git", "-C", dir, "cat-file", "blob", "HEAD:./" .. file,
    }, { text = true }):wait()
    if head.code == 0 then
        return head.stdout
    end
    local repo = vim.system({
        "git", "-C", dir, "rev-parse", "--is-inside-work-tree",
    }, { text = true }):wait()
    if repo.code == 0 and vim.trim(repo.stdout) == "true" then
        local ignored = vim.system({
            "git", "-C", dir, "check-ignore", "-q", "--", file,
        }):wait()
        if ignored.code == 1 then
            return ""
        end
    end
    return nil
end

M.get_changed_lines = function(original, current)
    local lines = {}
    for _, hunk in ipairs(vim.text.diff(original, current, {
        result_type = "indices",
    })) do
        for line = hunk[3], hunk[3] + hunk[4] - 1 do
            lines[#lines + 1] = line
        end
    end
    return lines
end

return M
