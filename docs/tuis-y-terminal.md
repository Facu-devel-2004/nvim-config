# TUIs y helpers de terminal (`<leader>o`)

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

Este módulo centraliza la apertura de herramientas TUI externas (`lazydocker`, `lazysql`, `lazyworktree`) y los helpers reutilizables de terminal en [`lua/util/terminal.lua`](../lua/util/terminal.lua), dejando el mapping en [`lua/config/keymaps.lua`](../lua/config/keymaps.lua).

---

## 1. Por qué se movieron de `<leader>l` a `<leader>o`

En LazyVim, **`<leader>l`** abre `:Lazy` de forma directa. Cuando existían atajos `<leader>ld`, `<leader>ls` y `<leader>lw`, Neovim tenía que esperar `timeoutlen` cada vez que pulsabas `<leader>l` para comprobar si ibas a teclear una segunda letra.

Al agrupar los lanzadores bajo **`<leader>o`** (`open/tuis` en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua)):
- `<leader>l` abre `:Lazy` instantáneamente sin demora.
- Queda un namespace claro y extensible para futuras herramientas externas (y se mantiene `<leader>gw` como acceso directo en el grupo Git para `lazyworktree`).

---

## 2. Helpers base en [`lua/util/terminal.lua`](../lua/util/terminal.lua)

| Función | Comportamiento |
| :--- | :--- |
| `M.open_vsplit(cmd)` | Acepta `string` o `string[]`, abre `vsplit`, ejecuta `:term <cmd>` y entra automáticamente en `startinsert` |
| `M.open_float(cmd, opts)` | Envuelve `require("snacks").terminal(cmd, opts)` para abrir terminales flotantes consistentes con el tema de LazyVim |

Además, [`lua/config/keymaps.lua`](../lua/config/keymaps.lua) define:
- **`<Esc><Esc>`** en modo terminal (`t`) → `<C-\><C-n>` para pasar rápidamente de modo terminal a modo normal.

---

## 3. Catálogo de TUIs y atajos

| Herramienta | Flotante | Vertical (`vsplit`) | Grupo Git |
| :--- | :--- | :--- | :--- |
| `lazydocker` | `<leader>od` | `<leader>oD` | — |
| `lazysql` | `<leader>os` | `<leader>oS` | — |
| `lazyworktree` | `<leader>ow` | `<leader>oW` | `<leader>gw` |

---

## 4. Cómo funciona `open_lazyworktree(opts)` por dentro

Al elegir un worktree dentro de `lazyworktree`, la TUI no puede cambiar el directorio del proceso padre (Neovim) directamente. Para lograr el cambio automático de carpeta:

1. Crea una ruta temporal con `vim.fn.tempname()` y ejecuta `lazyworktree --output-selection <temp_file>`.
2. Registra el callback `on_exit()`:
   - En modo flotante (`Snacks.terminal`): mediante `win = { on_close = on_exit }`.
   - En modo split (`opts.split = true`): mediante un autocmd `TermClose` (`buffer = buf, once = true`).
3. Cuando cerrás `lazyworktree` tras seleccionar una rama con `<Enter>`:
   - Lee `temp_file`, lo borra inmediatamente y limpia espacios con `vim.trim(lines[1])`.
   - Verifica `vim.fn.isdirectory(target_dir) == 1`.
   - Ejecuta `vim.cmd("cd " .. vim.fn.fnameescape(target_dir))` y muestra una notificación informativa (`title = "LazyWorktree"`).

---

## Cómo agregar una nueva TUI

Solo agregá los atajos en [`lua/config/keymaps.lua`](../lua/config/keymaps.lua) reutilizando los helpers existentes:

```lua
vim.keymap.set("n", "<leader>ob", function()
  terminal.open_float("btop")
end, { desc = "btop (Flotante)" })
```
