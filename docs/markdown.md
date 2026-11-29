# Sistema dual de Markdown (`<leader>M`)

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

El flujo de Markdown combina dos modos complementarios agrupados bajo **`<leader>M`** (grupo `markdown` en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua)):

1. **Renderizado en vivo dentro del buffer** con `render-markdown.nvim` ([`lua/plugins/markdown.lua`](../lua/plugins/markdown.lua)).
2. **Vista previa flotante completa con imágenes** usando `glow` + `chafa` y explorador interactivo `glow -t` ([`lua/util/markdown_preview.lua`](../lua/util/markdown_preview.lua)).

---

## 1. Atajos disponibles

| Atajo | Modo | Implementación | Acción |
| :--- | :--- | :--- | :--- |
| `<leader>Mr` | Normal | [`lua/plugins/markdown.lua`](../lua/plugins/markdown.lua) | Activa/desactiva `RenderMarkdown` en el buffer actual |
| `<leader>Mv` | Normal | [`lua/util/markdown_preview.lua`](../lua/util/markdown_preview.lua) | Abre/cierra la vista previa flotante (`glow` + `chafa`) |
| `<leader>Mg` | Normal | [`lua/util/markdown_preview.lua`](../lua/util/markdown_preview.lua) | Abre el explorador interactivo de Markdown (`glow -t`) |

---

## 2. Renderizado en buffer ([`lua/plugins/markdown.lua`](../lua/plugins/markdown.lua))

- Usa `MeanderingProgrammer/render-markdown.nvim` junto con `nvim-treesitter` y `nvim-mini/mini.icons`.
- Tiene lazy-loading por `ft` y `opts.file_types` para:
  - `markdown`, `norg`, `rmd`, `org` y `codecompanion` (para que los chats de CodeCompanion también se vean formateados).
- `<leader>Mr` ejecuta `<cmd>RenderMarkdown toggle<cr>` cuando querés ver el texto plano sin formato visual.

---

## 3. Vista previa flotante con `glow-chafa` ([`lua/util/markdown_preview.lua`](../lua/util/markdown_preview.lua))

### Cómo funciona `M.toggle()`

1. **Toggle limpio:** guarda referencias locales del módulo (`preview_win`, `preview_buf`). Si la ventana ya está abierta y es válida, la cierra, limpia estado y sale.
2. **Soporte para imágenes y cambios sin guardar:**
   - Si el archivo actual tiene extensión de imagen (`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.bmp`, `.svg`, `.ico`), pasa ese archivo directamente.
   - En cualquier otro caso (por ejemplo un `.md` con modificaciones todavía sin guardar), vuelca `vim.api.nvim_buf_get_lines(0, 0, -1, false)` a un `.md` temporal (`vim.fn.tempname() .. ".md"`), conservando `base_dir` del archivo original para resolver rutas de imágenes relativas.
3. **Renderizado ANSI en terminal pasivo:**
   - Crea un buffer scratch (`bufhidden = "wipe"`) dentro de una ventana flotante centrada del `86% × 84%`.
   - Abre un canal de terminal pasivo con `vim.api.nvim_open_term(preview_buf, {})` (sin shell interactivo).
   - Resuelve `glow-chafa` (`PATH` o `~/.local/bin/glow-chafa`) y lo lanza con `vim.fn.jobstart({ bin, target_file, base_dir, tostring(width - 4) })`.
   - En `on_stdout`, reenvía las secuencias ANSI al canal con `vim.api.nvim_chan_send(term_chan, table.concat(data, "\r\n"))`.
   - En `on_exit`, borra el archivo temporal si existía y posiciona el cursor en `{ 1, 0 }` dentro de `vim.schedule`.
4. **Cierre rápido:** mapea `q`, `<Esc>` y `<leader>Mv` en modo normal sobre el buffer flotante para detener el job (`vim.fn.jobstop`), borrar el temporal y cerrar la ventana.

### Explorador interactivo (`M.open_glow_tui`)

`<leader>Mg` llama a `require("snacks").terminal({ "glow", "-t" })` para navegar los archivos Markdown del proyecto actual con la TUI de Glow.

---

## Dependencias del sistema

- `glow`
- `chafa`
- Script ejecutable `glow-chafa` disponible en `PATH` o en `~/.local/bin/glow-chafa`
