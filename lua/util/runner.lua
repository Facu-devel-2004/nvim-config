local M = {}

local function append_args(cmd, extra_args)
  if extra_args and extra_args ~= "" then
    return cmd .. " " .. extra_args
  end
  return cmd
end

local function run_compiled_bin(ctx)
  return append_args(ctx.escaped_bin, ctx.extra_args)
end

-- Para escalar este sistema a nuevos lenguajes o perfiles de compilación,
-- agrega una nueva entrada en `M.runners` usando el `filetype` como clave.
-- Cada entrada admite:
--   - title (string): Título mostrado en la barra superior de la ventana flotante.
--   - uses_temp_bin (boolean): Si es true, crea un binario temporal y lo elimina al salir.
--   - build (fun(ctx): string?): Comando de compilación opcional (nil para interpretados).
--   - run (fun(ctx): string): Comando de ejecución.
M.runners = {
  cpp = {
    title = "C++ (g++)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("g++ -std=c++17 -Wall -Wextra %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  c = {
    title = "C (gcc)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("gcc -Wall -Wextra %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  python = {
    title = "Python",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("python3 " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
  rust = {
    title = "Rust (rustc)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("rustc %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  javascript = {
    title = "JavaScript (node)",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("node " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
  sh = {
    title = "Bash",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("bash " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
}

local runner_win = nil
local runner_buf = nil
local runner_job = nil
local runner_bin = nil

local function cleanup_runner_resources(job, bin)
  if job and job > 0 then
    pcall(vim.fn.jobstop, job)
  end
  if bin and bin ~= "" and vim.fn.filereadable(bin) == 1 then
    pcall(vim.fn.delete, bin)
  end
end

---Cierra la ventana flotante del ejecutor y limpia proceso/binario temporal.
function M.close()
  local win = runner_win
  local job = runner_job
  local bin = runner_bin

  runner_win = nil
  runner_buf = nil
  runner_job = nil
  runner_bin = nil

  cleanup_runner_resources(job, bin)

  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_win_close, win, true)
  end
end

local function build_runner_script(runner, ctx)
  local lines = {}

  if ctx.escaped_bin then
    table.insert(lines, "cleanup() {")
    table.insert(lines, "  rm -f " .. ctx.escaped_bin)
    table.insert(lines, "}")
    table.insert(lines, "trap cleanup EXIT INT TERM HUP")
  end

  if runner.build then
    local build_cmd = runner.build(ctx)
    table.insert(lines, string.format('printf "\\033[1;34m==> Compilando %s...\\033[0m\\n"', ctx.escaped_name))
    table.insert(lines, build_cmd)
    table.insert(lines, "build_status=$?")
    table.insert(lines, "if [ $build_status -ne 0 ]; then")
    table.insert(lines, '  printf "\\n\\033[1;31m✘ Error de compilación (código %d)\\033[0m\\n" "$build_status"')
    if ctx.escaped_bin then
      table.insert(lines, "  cleanup")
    end
    table.insert(lines, '  printf "\\nPresiona [Enter] para cerrar..."')
    table.insert(lines, "  read -r _")
    table.insert(lines, "  exit $build_status")
    table.insert(lines, "fi")
    table.insert(lines, 'printf "\\033[1;32m✔ Compilación exitosa. Ejecutando...\\033[0m\\n\\n"')
  else
    table.insert(lines, string.format('printf "\\033[1;34m==> Ejecutando %s...\\033[0m\\n\\n"', ctx.escaped_name))
  end

  table.insert(lines, runner.run(ctx))
  table.insert(lines, "run_status=$?")
  if ctx.escaped_bin then
    table.insert(lines, "cleanup")
  end
  table.insert(lines, 'printf "\\n\\033[90m────────────────────────────────────────\\033[0m\\n"')
  table.insert(lines, "if [ $run_status -eq 0 ]; then")
  table.insert(lines, '  printf "\\033[1;32m✔ Ejecución finalizada (código 0)\\033[0m\\n"')
  table.insert(lines, "else")
  table.insert(lines, '  printf "\\033[1;33m⚠ Ejecución finalizada (código %d)\\033[0m\\n" "$run_status"')
  table.insert(lines, "fi")
  table.insert(lines, 'printf "Presiona [Enter] para salir y limpiar..."')
  table.insert(lines, "read -r _")

  return table.concat(lines, "\n")
end

---Compila (si aplica) y ejecuta el archivo actual en una ventana flotante.
---@param opts? { with_args?: boolean }
function M.run(opts)
  opts = opts or {}

  local buf_name = vim.api.nvim_buf_get_name(0)
  if buf_name == "" then
    vim.notify("Guarda el archivo primero antes de ejecutarlo.", vim.log.levels.WARN, { title = "Code Runner" })
    return
  end

  local ft = vim.bo.filetype
  local runner = M.runners[ft]
  if not runner then
    vim.notify(
      string.format("No hay runner configurado para filetype '%s'. Agrégalo en M.runners (lua/util/runner.lua).", ft),
      vim.log.levels.WARN,
      { title = "Code Runner" }
    )
    return
  end

  local extra_args = ""
  if opts.with_args then
    local ok, input_args = pcall(vim.fn.input, "Argumentos de ejecución: ")
    if not ok then
      return
    end
    extra_args = vim.trim(input_args or "")
  end

  if vim.bo.modified then
    vim.cmd("silent! write")
  end

  local file = vim.fn.fnamemodify(buf_name, ":p")
  local dir = vim.fn.fnamemodify(file, ":h")
  local name = vim.fn.fnamemodify(file, ":t")
  local stem = vim.fn.fnamemodify(file, ":t:r")
  local bin = runner.uses_temp_bin and (dir .. "/." .. stem .. ".out.tmp") or nil

  local ctx = {
    file = file,
    dir = dir,
    name = name,
    stem = stem,
    bin = bin,
    escaped_file = vim.fn.shellescape(file),
    escaped_name = vim.fn.shellescape(name),
    escaped_bin = bin and vim.fn.shellescape(bin) or nil,
    extra_args = extra_args,
  }

  M.close()

  local width = math.floor(vim.o.columns * 0.80)
  local height = math.floor(vim.o.lines * 0.75)
  local row = math.floor((vim.o.lines - height) / 2) - 1
  local col = math.floor((vim.o.columns - width) / 2)

  runner_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[runner_buf].bufhidden = "wipe"
  runner_bin = bin

  runner_win = vim.api.nvim_open_win(runner_buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, row),
    col = math.max(0, col),
    style = "minimal",
    border = "rounded",
    title = string.format("  %s — %s ", runner.title, name),
    title_pos = "center",
  })

  local bash_script = build_runner_script(runner, ctx)
  local this_buf = runner_buf
  local this_bin = bin
  local this_job = nil

  vim.api.nvim_buf_call(this_buf, function()
    this_job = vim.fn.jobstart({ "bash", "-c", bash_script }, {
      term = true,
      cwd = ctx.dir,
      on_exit = function()
        vim.schedule(function()
          if runner_buf == this_buf then
            M.close()
          else
            cleanup_runner_resources(this_job, this_bin)
          end
        end)
      end,
    })
  end)

  runner_job = this_job

  for _, key in ipairs({ "<CR>", "q", "<Esc>" }) do
    vim.keymap.set("n", key, M.close, { buffer = this_buf, nowait = true, silent = true })
  end

  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = this_buf,
    once = true,
    callback = function()
      cleanup_runner_resources(this_job, this_bin)
      if runner_buf == this_buf then
        runner_win = nil
        runner_buf = nil
        runner_job = nil
        runner_bin = nil
      end
    end,
  })

  vim.cmd("startinsert")
end

local function apply_runner_lsp_keymaps(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if not M.runners[vim.bo[buf].filetype] then
    return
  end

  vim.keymap.set("n", "<leader>cr", function()
    M.run()
  end, { buffer = buf, desc = "Compilar y ejecutar código (Flotante)" })

  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if client:supports_method("textDocument/rename") then
      vim.keymap.set("n", "<leader>cN", vim.lsp.buf.rename, { buffer = buf, desc = "Rename (LSP)" })
      break
    end
  end
end

local function register_snacks_runner_keymaps()
  local ok, snacks = pcall(require, "snacks")
  if not ok or not snacks.keymap then
    return false
  end

  local function has_runner(buf)
    return buf ~= nil and vim.api.nvim_buf_is_valid(buf) and M.runners[vim.bo[buf].filetype] ~= nil
  end

  snacks.keymap.set("n", "<leader>cr", function()
    M.run()
  end, {
    lsp = {},
    enabled = has_runner,
    desc = "Compilar y ejecutar código (Flotante)",
  })

  snacks.keymap.set("n", "<leader>cN", vim.lsp.buf.rename, {
    lsp = { method = "textDocument/rename" },
    enabled = has_runner,
    desc = "Rename (LSP)",
  })

  return true
end

---Mantiene <leader>cr como ejecutor en buffers con runner configurado cuando se adjunta un LSP
---y deja el renombrado LSP disponible en <leader>cN (respetando <leader>cn de Neogen).
function M.setup_lsp_keymaps()
  register_snacks_runner_keymaps()

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("user_code_runner_lsp", { clear = true }),
    callback = function(args)
      if not register_snacks_runner_keymaps() then
        vim.schedule(function()
          apply_runner_lsp_keymaps(args.buf)
        end)
      end
    end,
  })
end

return M
