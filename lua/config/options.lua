-- Opciones cargadas antes del inicio de LazyVim (lazy.lua).
-- Solo define aquí opciones que difieren de los valores por defecto de LazyVim/Neovim:
-- https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua

-- Mostrar el título de la ventana
vim.opt.title = true
-- No crear archivos de intercambio (.swp) para evitar avisos E325
vim.opt.swapfile = false
-- Mantener al menos 10 líneas visibles por encima y por debajo del cursor al hacer scroll
vim.opt.scrolloff = 10
-- Mostrar los resultados de sustitución de comandos en una ventana dividida en tiempo real
vim.opt.inccommand = "split"
-- Permitir que las líneas ajustadas continúen indentadas
vim.opt.breakindent = true
-- Ajustar el texto visualmente (las líneas largas continúan abajo)
vim.opt.wrap = true
-- Añadir el directorio actual y todos los subdirectorios a la ruta (para comandos como :find)
vim.opt.path:append({ "**" })
-- Ignorar la carpeta node_modules al buscar archivos
vim.opt.wildignore:append({ "*/node_modules/*" })
-- Mantener la misma línea visual cuando se dividen ventanas
vim.opt.splitkeep = "cursor"

-- Añadir ~/.local/bin al PATH para herramientas CLI locales (agy, glow-chafa, etc.)
local local_bin = vim.fn.expand("~/.local/bin")
if not string.find(vim.env.PATH or "", local_bin, 1, true) then
  vim.env.PATH = (vim.env.PATH or "") .. ":" .. local_bin
end
