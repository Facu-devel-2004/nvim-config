local M = {}

local preview_win = nil
local preview_buf = nil

local img_exts = {
  [".png"] = true,
  [".jpg"] = true,
  [".jpeg"] = true,
  [".gif"] = true,
  [".webp"] = true,
  [".bmp"] = true,
  [".svg"] = true,
  [".ico"] = true,
}

---Alterna la ventana flotante de vista previa Markdown + Imágenes (glow + chafa).
function M.toggle()
  -- Si la ventana flotante ya está abierta, la cerramos
  if preview_win and vim.api.nvim_win_is_valid(preview_win) then
    vim.api.nvim_win_close(preview_win, true)
    preview_win = nil
    preview_buf = nil
    return
  end

  local current_file = vim.api.nvim_buf_get_name(0)
  local base_dir = current_file ~= "" and vim.fn.fnamemodify(current_file, ":p:h") or vim.fn.getcwd()
  local ext = current_file ~= "" and ("." .. vim.fn.fnamemodify(current_file, ":e"):lower()) or ""

  local target_file = current_file
  local temp_file = nil

  -- Si no es un archivo de imagen directo, volcamos las líneas actuales del buffer
  -- a un archivo temporal para poder previsualizar incluso cambios sin guardar
  if not img_exts[ext] then
    temp_file = vim.fn.tempname() .. ".md"
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    vim.fn.writefile(lines, temp_file)
    target_file = temp_file
  end

  local width = math.floor(vim.o.columns * 0.86)
  local height = math.floor(vim.o.lines * 0.84)
  local row = math.floor((vim.o.lines - height) / 2) - 1
  local col = math.floor((vim.o.columns - width) / 2)

  preview_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[preview_buf].bufhidden = "wipe"

  local title_name = current_file ~= "" and vim.fn.fnamemodify(current_file, ":t") or "Buffer"
  preview_win = vim.api.nvim_open_win(preview_buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, row),
    col = math.max(0, col),
    style = "minimal",
    border = "rounded",
    title = " 󰍔 Vista Previa: " .. title_name .. " (glow + chafa) [q / Esc para cerrar] ",
    title_pos = "center",
  })

  vim.wo[preview_win].wrap = true
  vim.wo[preview_win].cursorline = false

  local term_chan = vim.api.nvim_open_term(preview_buf, {})
  local bin = vim.fn.executable("glow-chafa") == 1 and "glow-chafa" or vim.fn.expand("~/.local/bin/glow-chafa")
  local cmd = {
    bin,
    target_file,
    base_dir,
    tostring(width - 4),
  }

  local job_id = vim.fn.jobstart(cmd, {
    on_stdout = function(_, data)
      if data and preview_buf and vim.api.nvim_buf_is_valid(preview_buf) then
        vim.api.nvim_chan_send(term_chan, table.concat(data, "\r\n"))
      end
    end,
    on_exit = function()
      if temp_file and vim.fn.filereadable(temp_file) == 1 then
        vim.fn.delete(temp_file)
      end
      vim.schedule(function()
        if preview_win and vim.api.nvim_win_is_valid(preview_win) then
          pcall(vim.api.nvim_win_set_cursor, preview_win, { 1, 0 })
        end
      end)
    end,
  })

  local function close_preview()
    if job_id and job_id > 0 then
      pcall(vim.fn.jobstop, job_id)
    end
    if temp_file and vim.fn.filereadable(temp_file) == 1 then
      vim.fn.delete(temp_file)
    end
    if preview_win and vim.api.nvim_win_is_valid(preview_win) then
      vim.api.nvim_win_close(preview_win, true)
    end
    preview_win = nil
    preview_buf = nil
  end

  -- Atajos para cerrar la ventana flotante rápidamente en modo normal
  for _, key in ipairs({ "q", "<Esc>", "<leader>Mv" }) do
    vim.keymap.set("n", key, close_preview, { buffer = preview_buf, nowait = true, silent = true })
  end
end

---Abre el explorador interactivo de archivos Markdown de Glow (TUI).
function M.open_glow_tui()
  require("snacks").terminal({ "glow", "-t" })
end

return M
