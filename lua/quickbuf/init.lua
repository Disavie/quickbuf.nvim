--/home/davis/nvim-plugins/quickbuf.nvim/lua/quickbuf/init.lua
local M = {}
-- name : id pairs
M.active_buffers = {}
M.state = {
    buf = -1,
    win = -1
}
M.parent_win = -1
_G.statusline_input = ""
local hide_unnamed_buffers = true

local function is_normal_buffer(bufnr)
    if not vim.api.nvim_buf_is_loaded(bufnr) then
        return false
    end

    local bt = vim.bo[bufnr].buftype
    local listed = vim.bo[bufnr].buflisted

    return bt == "" and listed
end

local remove_self = function()
   local self = vim.api.nvim_win_get_buf(0)
   for name, bid in pairs(M.active_buffers) do
        if bid == self then
            M.active_buffers[name] = nil
        end
   end
end


local function is_dir(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == "directory" or false
end

local populate_win = function()
    remove_self()
    local names = {}
    for name, id in pairs(M.active_buffers) do
        if id ~= nil then
            table.insert(names,name)
        end
    end
    vim.api.nvim_buf_set_lines(M.state.buf,0,-1, false,names)
end

local init = function()
    for _, bid in ipairs(vim.api.nvim_list_bufs()) do
        --sort out to only listed buffers 
        if is_normal_buffer(bid) then
            local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bid), ":~:.")
            if name ~= "" then
                M.active_buffers[name] = bid
            end
        end
    end

    M.state.buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_option_value("modifiable",true, { buf = M.state.buf} )
end

local check_new_buffers = function()
    --print(vim.inspect(M.active_buffers))
    for _, bid in ipairs(vim.api.nvim_list_bufs()) do
        if is_normal_buffer(bid) then
            local name =vim.api.nvim_buf_get_name(bid)
            if name == "" and not hide_unnamed_buffers then
                name = "Unnamed "..bid
                if M.active_buffers[name] == nil then
                    M.active_buffers[name] = bid
                end
            elseif not is_dir(name) ~= nil then
                name = vim.fn.fnamemodify(name, ":~:.")
                if M.active_buffers[name] == nil then
                    M.active_buffers[name] = bid
                end
            end
        end
    end
end


local remove_closed_buffers = function()
    local new_active = {}
    local bids = vim.api.nvim_list_bufs()
    -- Mark all active buffers
    for _, bid in ipairs(bids) do

        if is_normal_buffer(bid) then
            local name =vim.api.nvim_buf_get_name(bid)
            if name == "" and not hide_unnamed_buffers then
                name = "Unnamed "..bid
                if M.active_buffers[name] == bid then
                    new_active[name] = bid
                end
            elseif not is_dir(name) ~= nil then
                name = vim.fn.fnamemodify(name, ":~:.")
                if name ~= "" and name ~= "~"  then
                    if M.active_buffers[name] == bid then
                        new_active[name] = bid
                    end
                end
            end
        end
    end
    M.active_buffers = new_active
end


local prompt = function()
    local input = vim.fn.input( { prompt = "This buffer is not saved are you sure you want to delete it? [y/n] "} )
    if input == "y" then
        return true
    end
    return false
end

local close_deleted_buffers = function()

            print("TESTTESTTEST")
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)

    local current_set = {}
    for _, bname in ipairs(lines) do
        current_set[bname] = true
    end
    for name, b in pairs(M.active_buffers) do
        if not current_set[name] then
            if M.active_buffers[name] == vim.api.nvim_win_get_buf(M.parent_win) then
                local new_buf = vim.api.nvim_create_buf(true, false)
                local placeholder = "~"
                M.active_buffers[placeholder] = new_buf
                vim.api.nvim_win_set_buf(M.parent_win,M.active_buffers[placeholder])
            end

            local ismodified = vim.api.nvim_get_option_value("modified", { buf = b} )
            if ismodified then
                local v = prompt()
                if v then
                    print("here we go!")
                    M.active_buffers[name] = nil
                    vim.cmd("bd!"..b)
                else
                    populate_win()
                end
            else
                print("removing" .. name)
                M.active_buffers[name] = nil
                vim.cmd("bd"..b)
            end
        end
    end
end

local function resolve_path(input)
    input = vim.trim(input)
    local expanded = vim.fn.expand(input) -- handles ~ and $VARS
    if not expanded:match("^/") then
        local cwd = vim.api.nvim_win_is_valid(M.parent_win)
            and vim.fn.getcwd(M.parent_win)
            or vim.fn.getcwd()
        expanded = cwd .. "/" .. expanded
    end
    return vim.fs.normalize(expanded) -- also collapses "." and ".."
end

-- One canonical key format used everywhere
local function display_name(abs)
    return vim.fn.fnamemodify(abs, ":~:.")
end

local set_maps

local create_win = function()
    M.parent_win = vim.api.nvim_get_current_win()

     local ui = vim.api.nvim_list_uis()[1]
     local width = math.floor(ui.width * 0.3)
     local height = math.floor(ui.height * 0.3)
     local row = math.floor((ui.height - height) / 2)
     local col = math.floor((ui.width - width) / 2)

     local buf = nil


    M.state.win = vim.api.nvim_open_win(M.state.buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = row,
        col = col,
        --style = "minimal",
        border = "rounded",
    })
    set_maps()

    remove_closed_buffers()
    check_new_buffers()
    populate_win()
end

local close = function()
    if vim.api.nvim_win_is_valid(M.state.win) then
        vim.api.nvim_win_hide(M.state.win)
    end
end

M.setup = function()
    init()

    vim.api.nvim_create_user_command("QuickBufToggle", function()
        -- open and populate if closed
        if not vim.api.nvim_win_is_valid(M.state.win) then
            create_win()
        else
        -- hide
            vim.api.nvim_win_hide(M.state.win)
        end
    end, {} )


    vim.keymap.set("n",'<leader><leader>',function() vim.cmd("QuickBufToggle") end)
    
    set_maps = function()
      vim.keymap.set("n", "<Esc>", function() close() end, { buffer = M.state.buf, nowait = true })
      vim.keymap.set("n", "<C-c>", function() close() end, { buffer = M.state.buf, nowait = true })

      vim.keymap.set("n", "<CR>", function()
        local lineno = vim.api.nvim_win_get_cursor(M.state.win)[1]
        local lines = vim.api.nvim_buf_get_lines(M.state.buf, 0, -1, false)
        local word = lines[lineno]
        if not word or vim.trim(word) == "" then
          return
        end

        -- Existing entries are already keyed by display name; new ones need resolving
        local key = word
        if M.active_buffers[key] == nil then
          local abs = resolve_path(word)
          key = display_name(abs)

          if M.active_buffers[key] == nil then
            -- bufadd reuses an existing buffer for this path if there is one
            local new_buf = vim.fn.bufadd(abs)
            vim.bo[new_buf].buflisted = true
            vim.fn.bufload(new_buf)
            M.active_buffers[key] = new_buf
          end
        end

        if not vim.api.nvim_win_is_valid(M.parent_win) then
          vim.cmd.split()
          M.parent_win = vim.api.nvim_get_current_win()
        end
        vim.api.nvim_win_set_buf(M.parent_win, M.active_buffers[key])
        if vim.api.nvim_win_is_valid(M.state.win) then
          vim.api.nvim_win_hide(M.state.win)
        end
      end, { buffer = M.state.buf, nowait = true })
    end

      local group = vim.api.nvim_create_augroup("FloatingBuffers", { clear = true })
      vim.api.nvim_create_autocmd({'InsertLeave','TextChanged'}, {
          group = group,
          buffer = M.state.buf,
          callback = function()
              close_deleted_buffers()
          end,
      })
      vim.api.nvim_create_user_command("QuickBufLs", function()
          print(vim.inspect(M.active_buffers))


      end, {})

      vim.api.nvim_create_user_command("QuickBufDebug", function()
          vim.ui.input( { prompt = "This buffer is not saved are you sure you want to delete it? [y/n]"}, function(input)
              if input == "y" then
                  print("ok")
              else
                  print("dang")
              end
          end)
      end, {})

      vim.api.nvim_create_user_command("QuickBufRestart", function()
          M.active_buffers = {}
          create_win()
          M.active_buffers = {}
          vim.cmd("QuickBufToggle")
      end, {})
end

return M
