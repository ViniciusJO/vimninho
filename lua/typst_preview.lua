local M = {}

local uv = vim.uv

local config = {
    debounce = 1500,
    diff_cmd = "typst-diff",
    viewer_cmd = "mupdf",
    preview_dir = ".typst_preview",

    start_key = "<leader>tp",
    stop_key = "<leader>tP",
}

local state = {
    buf = nil,
    source = nil,
    root = nil,
    dir = nil,
    snapshot = nil,
    output = nil,
    staging = nil,

    timer = nil,
    diff_job = nil,
    viewer_job = nil,
    viewer_pid = nil,

    links = {},
    created_dir = false,
    generation = 0,
}

local function notify(message, level)
    vim.notify("[TypstPreview] " .. message, level or vim.log.levels.INFO)
end

local function exists(path)
    return uv.fs_lstat(path) ~= nil
end

local function mkdir(path)
    if exists(path) then
        return true
    end

    local ok, err = uv.fs_mkdir(path, 448) -- 0700
    if not ok then
        notify("Cannot create directory: " .. tostring(err), vim.log.levels.ERROR)
        return false
    end

    return true
end

local function write_file(path, content)
    local file, err = io.open(path, "wb")

    if not file then
        notify("Cannot write snapshot: " .. tostring(err), vim.log.levels.ERROR)
        return false
    end

    local ok, write_err = file:write(content)
    file:close()

    if not ok then
        notify("Snapshot write failed: " .. tostring(write_err), vim.log.levels.ERROR)
        return false
    end

    return true
end

local function buffer_content(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local content = table.concat(lines, "\n")

    if vim.bo[buf].endofline then
        content = content .. "\n"
    end

    return content
end

local function is_running(job)
    return job and job > 0 and vim.fn.jobwait({ job }, 0)[1] == -1
end

local function stop_diff()
    if is_running(state.diff_job) then
        vim.fn.jobstop(state.diff_job)
    end

    state.diff_job = nil
end

local function create_project_links()
    local request = uv.fs_scandir(state.root)

    if not request then
        notify("Cannot scan project directory", vim.log.levels.ERROR)
        return false
    end

    while true do
        local name = uv.fs_scandir_next(request)

        if not name then
            break
        end

        -- Never link the preview directory or the original entry file.
        if name ~= config.preview_dir
            and state.root .. "/" .. name ~= state.source then

            local target = state.root .. "/" .. name
            local link = state.dir .. "/" .. name

            if not exists(link) then
                local ok = uv.fs_symlink(target, link)

                if ok then
                    table.insert(state.links, link)
                end
            end
        end
    end

    return true
end

local function save_snapshot()
    if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
        return false
    end

    return write_file(
        state.snapshot,
        buffer_content(state.buf)
    )
end

local function start_viewer()
    if is_running(state.viewer_job) then
        return
    end

    if not vim.fn.executable(config.viewer_cmd) then
        notify(config.viewer_cmd .. " is not installed", vim.log.levels.ERROR)
        return
    end

    state.viewer_job = vim.fn.jobstart({
        config.viewer_cmd,
        state.output,
    }, {
        on_exit = function()
            state.viewer_job = nil
            state.viewer_pid = nil
        end,
    })

    if state.viewer_job <= 0 then
        notify("Could not start MuPDF", vim.log.levels.ERROR)
        state.viewer_job = nil
        return
    end

    state.viewer_pid = vim.fn.jobpid(state.viewer_job)
end

local function reload_viewer()
    if not is_running(state.viewer_job) then
        start_viewer()
        return
    end

    if state.viewer_pid then
        -- Linux SIGHUP: reload the currently viewed document.
        uv.kill(state.viewer_pid, 1)
    end
end

local function run_diff()
    if not state.buf then
        return
    end

    state.generation = state.generation + 1
    local generation = state.generation

    stop_diff()

    if not save_snapshot() then
        return
    end

    if not vim.fn.executable(config.diff_cmd) then
        notify(config.diff_cmd .. " is not installed", vim.log.levels.ERROR)
        return
    end

    -- Remove stale staging output.
    if exists(state.staging) then
        uv.fs_unlink(state.staging)
    end

    local stderr = {}

    local job = vim.fn.jobstart({
        config.diff_cmd,
        state.source,
        state.snapshot,
        "-o",
        state.staging,
    }, {
        cwd = state.root,

        on_stderr = function(_, data)
            if data then
                for _, line in ipairs(data) do
                    if line ~= "" then
                        table.insert(stderr, line)
                    end
                end
            end
        end,

        on_exit = function(_, exit_code)
            vim.schedule(function()
                -- Ignore results from an outdated compilation.
                if generation ~= state.generation then
                    return
                end

                state.diff_job = nil

                if exit_code ~= 0 then
                    notify(
                        "typst-diff failed:\n" .. table.concat(stderr, "\n"),
                        vim.log.levels.ERROR
                    )
                    return
                end

                if not exists(state.staging) then
                    notify("Diff PDF was not generated", vim.log.levels.ERROR)
                    return
                end

                -- Atomic replacement: MuPDF never sees a partially written PDF.
                local ok, err = uv.fs_rename(state.staging, state.output)

                if not ok then
                    notify("Cannot replace PDF: " .. tostring(err), vim.log.levels.ERROR)
                    return
                end

                reload_viewer()
            end)
        end,
    })

    if job <= 0 then
        notify("Could not start typst-diff", vim.log.levels.ERROR)
        return
    end

    state.diff_job = job
end

local function schedule_diff()
    if not state.timer then
        state.timer = uv.new_timer()
    end

    -- Snapshot immediately; only compilation is debounced.
    if not save_snapshot() then
        return
    end

    -- Invalidate and cancel any older compilation.
    state.generation = state.generation + 1
    stop_diff()

    state.timer:stop()

    state.timer:start(config.debounce, 0, vim.schedule_wrap(function()
        run_diff()
    end))
end

local function cleanup()
    if state.timer then
        state.timer:stop()
        state.timer:close()
        state.timer = nil
    end

    state.generation = state.generation + 1
    stop_diff()

    if is_running(state.viewer_job) then
        vim.fn.jobstop(state.viewer_job)
    end

    state.viewer_job = nil
    state.viewer_pid = nil

    -- Remove only files owned by this module.
    for _, path in ipairs({
        state.snapshot,
        state.output,
        state.staging,
    }) do
        if path and exists(path) then
            uv.fs_unlink(path)
        end
    end

    -- Remove only symlinks created by this session.
    for _, path in ipairs(state.links) do
        if exists(path) then
            uv.fs_unlink(path)
        end
    end

    -- Do not remove a directory containing unrelated user files.
    if state.dir and state.created_dir then
        uv.fs_rmdir(state.dir)
    end

    state.buf = nil
    state.source = nil
    state.root = nil
    state.dir = nil
    state.snapshot = nil
    state.output = nil
    state.staging = nil
    state.links = {}
    state.created_dir = false
end

function M.start()
    if state.buf then
        notify("Preview is already running")
        return
    end

    local buf = vim.api.nvim_get_current_buf()
    local source = vim.api.nvim_buf_get_name(buf)

    if source == "" then
        notify("Save the document before starting preview", vim.log.levels.ERROR)
        return
    end

    source = vim.fs.normalize(source)

    if not source:match("%.typ$") then
        notify("Current buffer is not a .typ file", vim.log.levels.ERROR)
        return
    end

    if not exists(source) then
        notify("Source file does not exist on disk", vim.log.levels.ERROR)
        return
    end

    state.buf = buf
    state.source = source
    state.root = vim.fs.dirname(source)
    state.dir = state.root .. "/" .. config.preview_dir

    state.snapshot = state.dir .. "/buffer.typ"
    state.output = state.dir .. "/diff.pdf"
    state.staging = state.dir .. "/diff.tmp.pdf"

    state.created_dir = not exists(state.dir)

    if not mkdir(state.dir) then
        cleanup()
        return
    end

    if not create_project_links() then
        cleanup()
        return
    end

    if not save_snapshot() then
        cleanup()
        return
    end

    -- Initial compilation does not wait for the debounce.
    run_diff()

    notify("Preview started: " .. state.output)
end

function M.stop()
    if not state.buf then
        notify("Preview is not running")
        return
    end

    cleanup()
    notify("Preview stopped")
end

function M.toggle()
    if state.buf then
        M.stop()
    else
        M.start()
    end
end

function M.setup(opts)
    config = vim.tbl_deep_extend("force", config, opts or {})

    local group = vim.api.nvim_create_augroup("TypstPreview", {
        clear = true,
    })

    vim.api.nvim_create_autocmd({
        "TextChanged",
        "TextChangedI",
    }, {
        group = group,
        callback = function(args)
            if args.buf == state.buf then
                schedule_diff()
            end
        end,
    })

    vim.api.nvim_create_autocmd("BufWritePost", {
        group = group,
        callback = function(args)
            if args.buf == state.buf then
                schedule_diff()
            end
        end,
    })

    vim.api.nvim_create_autocmd("BufWipeout", {
        group = group,
        callback = function(args)
            if args.buf == state.buf then
                cleanup()
            end
        end,
    })

    vim.api.nvim_create_user_command("TypstPreviewStart", M.start, {})
    vim.api.nvim_create_user_command("TypstPreviewStop", M.stop, {})
    vim.api.nvim_create_user_command("TypstPreviewToggle", M.toggle, {})

    vim.keymap.set("n", config.start_key, M.start, {
        desc = "Start Typst diff preview",
    })

    vim.keymap.set("n", config.stop_key, M.stop, {
        desc = "Stop Typst diff preview",
    })
end

return M

