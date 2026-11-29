local M = {}

local uv = vim.uv or vim.loop

local function get_ollama_endpoint()
  local raw = vim.trim(os.getenv("OLLAMA_HOST") or "")
  if raw == "" then
    return "127.0.0.1", 11434
  end

  local cleaned = raw:gsub("^https?://", ""):gsub("/.*$", "")
  local host, port_str = cleaned:match("^%[([^%]]+)%]:?(%d*)$")
  if not host then
    host, port_str = cleaned:match("^([^:]+):(%d+)$")
  end
  if not host then
    host = cleaned:gsub(":.*$", "")
  end
  if host == "" or host == "localhost" or host == "0.0.0.0" then
    host = "127.0.0.1"
  end

  local port = tonumber(port_str) or tonumber(cleaned:match(":(%d+)$")) or 11434
  return host, port
end

local function check_tcp_open(host, port, callback)
  local tcp = uv.new_tcp()
  if not tcp then
    vim.schedule(function()
      callback(false)
    end)
    return
  end

  local done = false
  local function finish(ok_conn)
    if done then
      return
    end
    done = true
    if not tcp:is_closing() then
      tcp:close()
    end
    vim.schedule(function()
      callback(ok_conn)
    end)
  end

  local ok = pcall(tcp.connect, tcp, host, port, function(err)
    finish(err == nil)
  end)
  if not ok then
    finish(false)
  end
end

---Abre una terminal en una división vertical e inicia en modo insertar.
---@param cmd string|string[]
function M.open_vsplit(cmd)
  local cmd_str = type(cmd) == "table" and table.concat(cmd, " ") or cmd
  vim.cmd("vsplit")
  vim.cmd("term " .. cmd_str)
  vim.cmd("startinsert")
end

---Abre una terminal flotante usando Snacks.
---@param cmd string|string[]
---@param opts? table
function M.open_float(cmd, opts)
  require("snacks").terminal(cmd, opts)
end

---Verifica de forma asíncrona si el servidor de Ollama está escuchando.
---@param callback fun(running: boolean)
function M.is_ollama_running(callback)
  local host, port = get_ollama_endpoint()
  check_tcp_open(host, port, callback)
end

---Verifica si Ollama ya está activo; si no, lo inicia desacoplado fuera del PTY y corre el modelo en vsplit.
---@param model string
function M.open_ollama(model)
  if vim.fn.executable("ollama") ~= 1 then
    vim.notify("El ejecutable 'ollama' no está disponible en PATH.", vim.log.levels.ERROR, { title = "Ollama" })
    return
  end

  local host, port = get_ollama_endpoint()
  local function launch_model()
    M.open_vsplit("ollama run " .. vim.fn.shellescape(model))
  end

  check_tcp_open(host, port, function(running)
    if running then
      launch_model()
      return
    end

    vim.notify("Iniciando servidor de Ollama en segundo plano...", vim.log.levels.INFO, { title = "Ollama" })
    local job_id = vim.fn.jobstart({ "sh", "-c", "exec ollama serve </dev/null >/dev/null 2>&1" }, { detach = true })
    if job_id <= 0 then
      vim.notify("No se pudo iniciar 'ollama serve' en segundo plano.", vim.log.levels.ERROR, { title = "Ollama" })
      return
    end

    local attempts = 0
    local max_attempts = 25
    local function wait_for_server()
      attempts = attempts + 1
      check_tcp_open(host, port, function(ready)
        if ready then
          launch_model()
        elseif attempts < max_attempts then
          vim.defer_fn(wait_for_server, 200)
        else
          vim.notify(
            string.format("Ollama no respondió en %s:%d tras esperar el arranque.", host, port),
            vim.log.levels.ERROR,
            { title = "Ollama" }
          )
        end
      end)
    end

    vim.defer_fn(wait_for_server, 200)
  end)
end

---Abre Antigravity CLI (agy) en una división vertical.
---@param opts? { continue?: boolean }
function M.open_antigravity(opts)
  opts = opts or {}
  local bin = vim.fn.executable("agy") == 1 and "agy" or vim.fn.expand("~/.local/bin/agy")
  local cmd = opts.continue and (bin .. " -c") or bin
  M.open_vsplit(cmd)
end

---Abre lazyworktree en flotante o vsplit y cambia el directorio al worktree seleccionado.
---@param opts? { split?: boolean }
function M.open_lazyworktree(opts)
  opts = opts or {}
  local temp_file = vim.fn.tempname()
  local cmd = { "lazyworktree", "--output-selection", temp_file }

  local function on_exit()
    if vim.fn.filereadable(temp_file) == 1 then
      local lines = vim.fn.readfile(temp_file)
      vim.fn.delete(temp_file)
      if #lines > 0 and lines[1] ~= "" then
        local target_dir = vim.trim(lines[1])
        if vim.fn.isdirectory(target_dir) == 1 then
          vim.cmd("cd " .. vim.fn.fnameescape(target_dir))
          vim.notify("Cambiado al worktree: " .. target_dir, vim.log.levels.INFO, { title = "LazyWorktree" })
        end
      end
    end
  end

  if opts.split then
    M.open_vsplit(cmd)
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_create_autocmd("TermClose", {
      buffer = buf,
      once = true,
      callback = function()
        on_exit()
      end,
    })
  else
    M.open_float(cmd, {
      win = {
        on_close = on_exit,
      },
    })
  end
end

return M
