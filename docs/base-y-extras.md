# Base, opciones y LazyVim Extras

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

Este documento detalla la capa de arranque y configuración base ([`init.lua`](../init.lua), [`lazyvim.json`](../lazyvim.json) y [`lua/config/`](../lua/config/)), explicando cómo se cargan los módulos, qué opciones difieren de los valores por defecto de LazyVim y cómo escalar la carpeta de plugins.

---

## 1. Cadena de arranque (`init.lua` → `lazy.lua` → LazyVim)

```mermaid
flowchart LR
  Init["init.lua"] --> LazyCfg["lua/config/lazy.lua"]
  LazyCfg --> Bootstrap["Clona lazy.nvim si falta y agrega al rtp"]
  Bootstrap --> Setup["require('lazy').setup"]
  Setup --> LV["LazyVim/LazyVim (import lazyvim.plugins)"]
  LV --> Extras["lazyvim.json (xtras.lua por prioridad)"]
  Extras --> UserOpts["lua/config/options.lua"]
  Extras --> UserPlugins["lua/plugins/*.lua (import plugins)"]
  UserPlugins --> VeryLazy["Evento VeryLazy: autocmds.lua y keymaps.lua"]
```

- **[`init.lua`](../init.lua)**: contiene únicamente `require("config.lazy")`.
- **[`lua/config/lazy.lua`](../lua/config/lazy.lua)**:
  - Verifica si `~/.local/share/nvim/lazy/lazy.nvim` existe; si falta, clona la rama `stable` con `--filter=blob:none`.
  - Define `spec` con únicamente dos entradas:
    1. `{ "LazyVim/LazyVim", import = "lazyvim.plugins" }`
    2. `{ import = "plugins" }`
  - Mantiene `defaults.lazy = false` y `defaults.version = false`, `checker = { enabled = true, notify = false }`, `install = { colorscheme = { "tokyonight", "habamax" } }` y deshabilita plugins RTP innecesarios (`gzip`, `tarPlugin`, `tohtml`, `tutor`, `zipPlugin`).

> **Nota técnica sobre escalabilidad de `lua/plugins/`:**
> `lazy.nvim` con `{ import = "plugins" }` **no escanea subcarpetas de forma recursiva**. Si en el futuro `lua/plugins/` supera ~40 specs y preferís dividirlo en subdirectorios (como `lua/plugins/lang/`, `lua/plugins/ai/`, `lua/plugins/ui/`), solo hay que agregar `{ import = "plugins.lang" }`, `{ import = "plugins.ai" }`, etc. dentro de `spec` en [`lua/config/lazy.lua`](../lua/config/lazy.lua).

---

## 2. Centralización de LazyVim Extras (`lazyvim.json`)

Todos los **20 extras oficiales** de LazyVim están centralizados en [`lazyvim.json`](../lazyvim.json) en lugar de repartirse entre `lazy.lua` y `lazyvim.json`.

**Por qué funciona mejor así:**
1. La interfaz `:LazyExtras` refleja el 100% de lo que está instalado y activo.
2. LazyVim ordena automáticamente los extras según su tabla interna de prioridades (`xtras.lua`) antes de cargar `lua/plugins/`, evitando errores de orden de importación.

<details>
<summary>Lista completa de los 20 LazyVim Extras activos</summary>

| Categoría | Extras en `lazyvim.json` |
| :--- | :--- |
| **Lenguajes (10)** | `lang.clangd`, `lang.cmake`, `lang.docker`, `lang.java`, `lang.json`, `lang.python`, `lang.rust`, `lang.sql`, `lang.tailwind`, `lang.typescript` |
| **Linting y formateo (2)** | `linting.eslint`, `formatting.prettier` |
| **Debugging y testing (3)** | `dap.core`, `dap.nlua`, `test.core` |
| **Edición, navegación y utilidades (5)** | `coding.neogen`, `coding.yanky`, `editor.aerial`, `editor.harpoon2`, `util.mini-hipatterns` |

</details>

---

## 3. Opciones personalizadas ([`lua/config/options.lua`](../lua/config/options.lua))

LazyVim carga primero sus propias opciones (`lazyvim.config.options`) y después `config.options`. Para mantener el archivo auditable, [`lua/config/options.lua`](../lua/config/options.lua) guarda **solo** las opciones que cambian respecto a los defaults de LazyVim/Neovim:

| Opción | Valor aquí | Default LazyVim / Neovim | Motivo |
| :--- | :--- | :--- | :--- |
| `vim.opt.title` | `true` | `false` (Neovim) | Muestra nombre de archivo/proyecto en el título de la terminal/ventana |
| `vim.opt.swapfile` | `false` | `true` (Neovim) | Evita archivos `.swp` y avisos `E325` (ya se usa `undofile = true` de LazyVim) |
| `vim.opt.scrolloff` | `10` | `4` (LazyVim) | Mantiene más líneas de contexto visible arriba y abajo del cursor |
| `vim.opt.inccommand` | `"split"` | `"nosplit"` (LazyVim) | Muestra vista previa dividida en tiempo real al usar `:%s/...` |
| `vim.opt.breakindent` | `true` | `false` (Neovim) | Mantiene la indentación visual en líneas largas ajustadas |
| `vim.opt.wrap` | `true` | `false` (LazyVim) | Ajusta líneas largas visualmente dentro de la ventana |
| `vim.opt.path` | `+ "**"` | sin `**` | Permite buscar en subdirectorios con `:find` |
| `vim.opt.wildignore` | `+ "*/node_modules/*"` | vacío | Excluye `node_modules` de completados y búsquedas nativas `:find` |
| `vim.opt.splitkeep` | `"cursor"` | `"screen"` (LazyVim) | Mantiene el cursor estable al abrir/cerrar splits |
| `vim.env.PATH` | `+ ~/.local/bin` | PATH del sistema | Expone herramientas locales (`agy`, `glow-chafa`, etc.) usando `string.find` para no duplicar la entrada en recargas |

---

## 4. Autocmds y Keymaps base

- **[`lua/config/autocmds.lua`](../lua/config/autocmds.lua)**:
  - Se eliminaron las copias manuales de autocmds predeterminados de LazyVim (`checktime`, `highlight_yank`, `resize_splits`, `last_loc`, `close_with_q`, `man_unlisted`, `wrap_spell`, `json_conceal`, `auto_create_dir`) porque LazyVim los carga automáticamente antes de este archivo. Así se evita pisar correcciones futuras de LazyVim o introducir errores al copiar.
  - Queda listo para sumar autocmds propios usando augroups con prefijo `user_` (por ejemplo `user_code_runner_lsp` en [`lua/util/runner.lua`](../lua/util/runner.lua)).

- **[`lua/config/keymaps.lua`](../lua/config/keymaps.lua)**:
  - No contiene implementación pesada: importa [`util.terminal`](../lua/util/terminal.lua), [`util.markdown_preview`](../lua/util/markdown_preview.lua) y [`util.runner`](../lua/util/runner.lua), declara los atajos globales (`t` `<Esc><Esc>`, `<leader>a*`, `<leader>o*`, `<leader>gw`, `<leader>M*`, `<leader>cr`/`<leader>cE`) y llama a `runner.setup_lsp_keymaps()`.

---

## Cómo extender esta capa

- **Agregar un extra oficial de LazyVim:** ejecutá `:LazyExtras` dentro de Neovim (o añadí la cadena al array `"extras"` de [`lazyvim.json`](../lazyvim.json)) y dejá [`lua/config/lazy.lua`](../lua/config/lazy.lua) intacto.
- **Agregar un autocmd propio:** crealo en [`lua/config/autocmds.lua`](../lua/config/autocmds.lua) usando un grupo `vim.api.nvim_create_augroup("user_<nombre>", { clear = true })`.
