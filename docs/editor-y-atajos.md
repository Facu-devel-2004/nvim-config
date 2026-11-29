# Editor, Telescope y resolución de atajos

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

Este documento describe los plugins de navegación y edición agrupados en [`lua/plugins/editor.lua`](../lua/plugins/editor.lua) y la organización de grupos en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua), junto con el motivo técnico detrás de cada reasignación de atajos frente a LazyVim.

---

## 1. Telescope (`nvim-telescope/telescope.nvim`)

### Configuración interna

- **Lazy-loading limpio:** usa `cmd = "Telescope"` y la tabla `keys` en lugar de `event = "VeryLazy"`, evitando cargar Telescope al iniciar si no se invoca.
- **Extensiones cargadas:**
  - `nvim-telescope/telescope-fzf-native.nvim` (`build = "make"`, `fuzzy = true`, `smart_case`).
  - `nvim-telescope/telescope-file-browser.nvim`.
  - Ambas se cargan dentro de `config` con `pcall(telescope.load_extension, ...)` para evitar errores si faltara compilar la extensión nativa en un entorno nuevo.
- **Atajo `<leader>rp` (gestión de plugins propios):**
  - Usa `vim.fn.stdpath("config") .. "/lua/plugins"` (sin rutas hardcodeadas a `~/.config/nvim`).
  - Dentro del prompt en modo insertar, **`<C-y>`** toma el texto escrito y abre/crea `lua/plugins/<nombre>.lua` usando `vim.fn.fnameescape(...)`.

### Atajos de Telescope

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>pp` | Normal | `git_files({ show_untracked = true })` |
| `<leader>pe` | Normal | `buffers()` |
| `<leader>pf` | Normal | `find_files()` |
| `<leader>ph` | Normal | `help_tags()` |
| `<leader>pb` | Normal | `file_browser` en el directorio del buffer actual (`path = "%:h:p"`) |
| `<leader>gs` | Normal | `git_status()` |
| `<leader>gc` | Normal | `git_bcommits()` (commits del archivo actual) |
| `<leader>gR` | Normal | `git_branches()` |
| `<leader>rp` | Normal | Buscar o crear archivos en `lua/plugins/` (`<C-y>` crea nuevo) |

---

## 2. Resolución de conflictos con LazyVim, Snacks y Yanky

| Conflicto original | Qué se hizo en [`editor.lua`](../lua/plugins/editor.lua) | Por qué |
| :--- | :--- | :--- |
| **`<leader>gs`** (`snacks_picker` vs `telescope.nvim`) | Se agregó un override mínimo en `folke/snacks.nvim` con `{ "<leader>gs", false }` | Como `snacks.nvim` usa `lazy = false` y `telescope.nvim` usa `cmd = "Telescope"`, sin este override `<leader>gs` quedaba apuntando a `Snacks.picker.git_status()` en el arranque en lugar de Telescope |
| **`<leader>p`** (`yanky.nvim` vs grupo `<leader>p` de Telescope) | Se deshabilitó `{ "<leader>p", false, mode = { "n", "x" } }` en `gbprod/yanky.nvim` y se reasignó a **`<leader>sy`** | Eliminó la colisión de `which-key` y liberó `<leader>p*` exclusivamente para Telescope |
| **`<leader>bb`** (`file_browser` vs LazyVim) | Movido a **`<leader>pb`** | Restaura `<leader>bb` para `Switch to Other Buffer` de LazyVim |
| **`<leader>gb`** (`git_branches` vs LazyVim) | Movido a **`<leader>gR`** | Restaura `<leader>gb` para `Git Blame Line` (`Snacks.picker.git_log_line`) de LazyVim |

El atajo `<leader>sy` de Yanky respeta el picker activo de LazyVim (`telescope`, `snacks` o fallback `:YankyRingHistory`).

---

## 3. Otros plugins de [`lua/plugins/editor.lua`](../lua/plugins/editor.lua)

- **`stevearc/aerial.nvim`**: fijado a `branch = "nvim-0.11"` (complementa el extra `editor.aerial` de [`lazyvim.json`](../lazyvim.json)).
- **`folke/todo-comments.nvim`**: usa `merge_keywords = true` para conservar los marcadores por defecto (`TODO`, `FIX`, `HACK`, `NOTE`, etc.) y añade `DONE` con alias `LISTO` y `HECHO`.

---

## 4. Registro de grupos en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua)

LazyVim declara `opts_extend = { "spec" }` en `which-key.nvim`, lo que permite **extender** (y no sobrescribir) la lista de grupos pasando únicamente los grupos propios en `opts.spec`:

| Grupo | Etiqueta en Which-Key | Modos |
| :--- | :--- | :--- |
| `<leader>a` | `ai` | `n`, `v` |
| `<leader>o` | `open/tuis` | `n` |
| `<leader>M` | `markdown` | `n` |
| `<leader>p` | `telescope` | `n` |
| `<leader>r` | `config` | `n` |
