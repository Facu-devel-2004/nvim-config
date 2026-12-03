-- Los atajos de teclado (Keymaps) se cargan automáticamente en el evento VeryLazy.
-- Atajos por defecto de LazyVim: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- La lógica de ventanas flotantes, terminales y ejecutores vive desacoplada en lua/util/.

local terminal = require("util.terminal")
local markdown_preview = require("util.markdown_preview")
local runner = require("util.runner")

-- ==========================================
-- TERMINAL DE NEOVIM
-- ==========================================
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Salir al modo normal (Terminal)" })

-- ==========================================
-- HERRAMIENTAS DE IA (<leader>a)
-- ==========================================
vim.keymap.set("n", "<leader>ag", function()
  terminal.open_antigravity()
end, { desc = "Abrir Antigravity (Gemini)" })

vim.keymap.set("n", "<leader>aG", function()
  terminal.open_antigravity({ continue = true })
end, { desc = "Continuar chat anterior Antigravity (agy -c)" })

vim.keymap.set("n", "<leader>a1", function()
  terminal.open_ollama("qwen3.5:4b")
end, { desc = "Abrir Ollama (qwen3.5:4b)" })

vim.keymap.set("n", "<leader>a2", function()
  terminal.open_ollama("qwen3.5:9b")
end, { desc = "Abrir Ollama (qwen3.5:9b)" })

vim.keymap.set("n", "<leader>a3", function()
  terminal.open_ollama("qwen3:1.7b")
end, { desc = "Abrir Ollama (qwen3:1.7b)" })

-- ==========================================
-- OPEN / TUIs (<leader>o) y GIT WORKTREES
-- ==========================================
vim.keymap.set("n", "<leader>od", function()
  terminal.open_float("lazydocker")
end, { desc = "Lazydocker (Flotante)" })

vim.keymap.set("n", "<leader>oD", function()
  terminal.open_vsplit("lazydocker")
end, { desc = "Lazydocker (Vertical)" })

vim.keymap.set("n", "<leader>os", function()
  terminal.open_float("lazysql")
end, { desc = "Lazysql (Flotante)" })

vim.keymap.set("n", "<leader>oS", function()
  terminal.open_vsplit("lazysql")
end, { desc = "Lazysql (Vertical)" })

vim.keymap.set("n", "<leader>ow", function()
  terminal.open_lazyworktree()
end, { desc = "Lazyworktree (Flotante)" })

vim.keymap.set("n", "<leader>oW", function()
  terminal.open_lazyworktree({ split = true })
end, { desc = "Lazyworktree (Vertical)" })

vim.keymap.set("n", "<leader>gw", function()
  terminal.open_lazyworktree()
end, { desc = "Git Worktrees (Lazyworktree)" })

-- ==========================================
-- VISTA PREVIA DE MARKDOWN (<leader>M)
-- ==========================================
vim.keymap.set("n", "<leader>Mv", function()
  markdown_preview.toggle()
end, { desc = "Vista previa Markdown + Imágenes (glow + chafa)" })

vim.keymap.set("n", "<leader>Mg", function()
  markdown_preview.open_glow_tui()
end, { desc = "Explorador interactivo Glow (TUI)" })

-- ==========================================
-- EJECUTOR DE CÓDIGO EN VENTANA FLOTANTE (<leader>c)
-- ==========================================
vim.keymap.set("n", "<leader>cr", function()
  runner.run()
end, { desc = "Compilar y ejecutar código (Flotante)" })

vim.keymap.set("n", "<leader>cE", function()
  runner.run({ with_args = true })
end, { desc = "Compilar y ejecutar con argumentos (Flotante)" })

vim.keymap.set("n", "<leader>cp", function()
  runner.run_project()
end, { desc = "Compilar y ejecutar proyecto (Flotante)" })

vim.keymap.set("n", "<leader>cP", function()
  runner.run_project({ with_args = true })
end, { desc = "Compilar y ejecutar proyecto con argumentos (Flotante)" })

runner.setup_lsp_keymaps()

-- ==========================================
-- ATAJOS LIBERADOS DE LAZYVIM
-- ==========================================
pcall(vim.keymap.del, "n", "<leader>wd")
pcall(vim.keymap.del, "n", "<leader>wm")
