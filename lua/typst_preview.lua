local M = {}

local config = {
    preview_dir = ".typst_preview",
    snapshot_name = "buffer.typ",
    output_name = "diff.pdf",
    temp_output_name = "diff.tmp.pdf",

    debounce_ms = 1500,

    diff_command = "typst-diff",
    viewer_command = "mupdf",

    start_mapping = "<leader>tp",
    stop_mapping = "<leader>tP",
}

local state = {
    active = false,

    buf = nil,
    source = nil,
    root = nil,
    dir = nil,

    snapshot = nil,
    output = nil,
    temp_output = nil,

    timer = nil,
    diff_job = nil,
    viewer_pid = nil,

    links = {},
    created_dir = false,

    augroup = nil,
}

local function notify(message, level)
    vim.notify(message, level or vim.log.levels.INFO)
end

local function exists(path)
    return vim.uv.fs_lstat(path) ~= nil
end

local function join(...)
    return table.concat({ ... }, "/")
end

local function is_executable(command)
    return vim.fn.executable(command) == 1
end

local function stop_diff_job()
    if state.diff_job then
        pcall(vim.fn.jobstop, state.diff_job)
        state.diff_job = nil
    end
end

local function close_viewer()
    if state.viewer_pid then
        pcall(vim.uv.kill, state.viewer_pid, 15)
        state.viewer_pid = nil
    end
end

local function remove_file(path)
    if exists(path) then
        vim.uv.fs_unlink(path)
    end
end

local function save_snapshot()
    if not vim.api.nvim_buf_is_valid(state.buf) then
        return false
    end

    local lines = vim.api.nvim_buf_get_lines(
        state.buf,
        0,
        -1,
        false
    )

    local content = table.concat(lines, "\n")

    if vim.api.nvim_get_option_value("endofline", {
        buf = state.buf,
    }) then
        content = content .. "\n"
    end

    local fd, err = vim.uv.fs_open(state.snapshot, "w", 420)

    if not fd then
        notify("Cannot open snapshot: " .. tostring(err), vim.log.levels.ERROR)
        return false
    end

    if type(fd) ~= "number" then
      notify("Invalid file descriptor", vim.log.levels.ERROR)
      return false
    end

    local _, write_err = vim.uv.fs_write(fd, content, 0)
    vim.uv.fs_close(fd)

    if write_err then
        notify("Cannot write snapshot: " .. tostring(write_err), vim.log.levels.ERROR)
        return false
    end

    return true
end

-- Refresh symlinks for all project entries.
--
-- Regular files already present in the preview directory are preserved.
-- Existing symlinks are recreated to avoid stale or dangling targets.
local function refresh_project_links()
    local request, err = vim.uv.fs_scandir(state.root)

    if not request then
        notify(
            "Cannot scan project directory: " .. tostring(err),
            vim.log.levels.ERROR
        )
        return false
    end

    local discovered = {}

    while true do
        local name = vim.uv.fs_scandir_next(request)

        if not name then
            break
        end

        local target = join(state.root, name)
        local link = join(state.dir, name)

        if name ~= config.preview_dir and target ~= state.source then
            discovered[link] = true

            local stat = vim.uv.fs_lstat(link)

            -- Preserve manually created regular files.
            if not stat or stat.type == "link" then
                -- Remove an existing symlink, even if it is dangling.
                if stat then
                    vim.uv.fs_unlink(link)
                end

                local ok, link_err = vim.uv.fs_symlink(target, link)

                if not ok then
                    notify(
                        "Cannot link " .. name .. ": " .. tostring(link_err),
                        vim.log.levels.ERROR
                    )
                    return false
                end

                state.links[link] = true
            end
        end
    end

    -- Remove symlinks belonging to files that no longer exist.
    for link in pairs(state.links) do
        if not discovered[link] then
            if exists(link) then
                vim.uv.fs_unlink(link)
            end

            state.links[link] = nil
        end
    end

    return true
end

local function open_viewer()
    if state.viewer_pid then
        -- SIGHUP makes MuPDF reload the document.
        local ok = pcall(vim.uv.kill, state.viewer_pid, 1)

        if ok then
            return
        end

        state.viewer_pid = nil
    end

    local job = vim.fn.jobstart({
        config.viewer_command,
        state.output,
    }, {
        detach = true,
    })

    if job <= 0 then
        notify("Could not start MuPDF", vim.log.levels.ERROR)
        return
    end

    state.viewer_pid = vim.fn.jobpid(job)
end

local function run_diff()
    if not state.active then
        return
    end

    if not vim.api.nvim_buf_is_valid(state.buf) then
        return
    end

    -- Refresh project files before compiling. This ensures newly added
    -- bibliography files, images, and other assets are available.
    if not refresh_project_links() then
        return
    end

    if not save_snapshot() then
        return
    end

    stop_diff_job()

    remove_file(state.temp_output)

    local job = vim.fn.jobstart({
        config.diff_command,
        state.source,
        state.snapshot,
        "-o",
        state.temp_output,
    }, {
        cwd = state.root,

        on_exit = function(_, code)
            vim.schedule(function()
                state.diff_job = nil

                if not state.active then
                    return
                end

                if code ~= 0 then
                    notify(
                        "typst-diff failed with exit code " .. code,
                        vim.log.levels.ERROR
                    )
                    return
                end

                if not exists(state.temp_output) then
                    notify(
                        "typst-diff did not produce an output PDF",
                        vim.log.levels.ERROR
                    )
                    return
                end

                local ok, err = vim.uv.fs_rename(
                    state.temp_output,
                    state.output
                )

                if not ok then
                    notify(
                        "Could not update preview PDF: " .. tostring(err),
                        vim.log.levels.ERROR
                    )
                    return
                end

                open_viewer()
            end)
        end,
    })

    if job <= 0 then
        state.diff_job = nil
        notify("Could not start typst-diff", vim.log.levels.ERROR)
        return
    end

    state.diff_job = job
end

local function schedule_diff()
    if not state.active or not state.timer then
        return
    end

    state.timer:stop()

    state.timer:start(config.debounce_ms, 0, function()
        vim.schedule(run_diff)
    end)
end

local function cleanup()
    if state.timer then
        state.timer:stop()
        state.timer:close()
        state.timer = nil
    end

    stop_diff_job()
    close_viewer()

    if state.augroup then
        pcall(vim.api.nvim_del_augroup_by_id, state.augroup)
        state.augroup = nil
    end

    remove_file(state.snapshot)
    remove_file(state.output)
    remove_file(state.temp_output)

    for path in pairs(state.links) do
        if exists(path) then
            vim.uv.fs_unlink(path)
        end
    end

    state.links = {}

    -- Only remove the directory if this module created it.
    if state.created_dir then
        pcall(vim.uv.fs_rmdir, state.dir)
    end

    state.active = false
    state.buf = nil
    state.source = nil
    state.root = nil
    state.dir = nil
    state.snapshot = nil
    state.output = nil
    state.temp_output = nil
    state.created_dir = false
end

function M.start()
    if state.active then
        notify("Typst preview is already running")
        return
    end

    local buf = vim.api.nvim_get_current_buf()
    local source = vim.api.nvim_buf_get_name(buf)

    if source == "" then
        notify("Buffer has no file name", vim.log.levels.ERROR)
        return
    end

    if not source:match("%.typ$") then
        notify("Current buffer is not a Typst file", vim.log.levels.ERROR)
        return
    end

    if not is_executable(config.diff_command) then
        notify(
            "Command not found: " .. config.diff_command,
            vim.log.levels.ERROR
        )
        return
    end

    if not is_executable(config.viewer_command) then
        notify(
            "Command not found: " .. config.viewer_command,
            vim.log.levels.ERROR
        )
        return
    end

    state.buf = buf
    state.source = vim.fn.fnamemodify(source, ":p")
    state.root = vim.fn.fnamemodify(state.source, ":h")

    state.dir = join(state.root, config.preview_dir)

    state.snapshot = join(state.dir, config.snapshot_name)
    state.output = join(state.dir, config.output_name)
    state.temp_output = join(state.dir, config.temp_output_name)

    state.created_dir = not exists(state.dir)

    local ok, err = vim.fn.mkdir(state.dir, "p")

    if ok == 0 and not exists(state.dir) then
        notify(
            "Cannot create preview directory: " .. tostring(err),
            vim.log.levels.ERROR
        )
        return
    end

    state.links = {}
    state.active = true

    state.timer = vim.uv.new_timer()

    if not refresh_project_links() then
        cleanup()
        return
    end

    state.augroup = vim.api.nvim_create_augroup(
        "TypstPreview",
        { clear = true }
    )

    vim.api.nvim_create_autocmd({
        "TextChanged",
        "TextChangedI",
        "BufWritePost"
    }, {
        group = state.augroup,
        buffer = buf,
        callback = schedule_diff,
    })

    vim.api.nvim_create_autocmd("VimLeavePre", {
        group = state.augroup,
        callback = cleanup,
    })

    notify("Typst preview started")

    -- Generate the initial preview.
    run_diff()
end

function M.stop()
    if not state.active then
        notify("Typst preview is not running")
        return
    end

    cleanup()
    notify("Typst preview stopped")
end

function M.toggle()
    if state.active then
        M.stop()
    else
        M.start()
    end
end

function M.setup(opts)
    opts = opts or {}

    config = vim.tbl_deep_extend("force", config, opts)

    vim.api.nvim_create_user_command(
        "TypstPreviewStart",
        M.start,
        {}
    )

    vim.api.nvim_create_user_command(
        "TypstPreviewStop",
        M.stop,
        {}
    )

    vim.api.nvim_create_user_command(
        "TypstPreviewToggle",
        M.toggle,
        {}
    )

    if config.start_mapping then
        vim.keymap.set("n", config.start_mapping, M.start, {
            desc = "Start Typst preview",
        })
    end

    if config.stop_mapping then
        vim.keymap.set("n", config.stop_mapping, M.stop, {
            desc = "Stop Typst preview",
        })
    end
end

return M
