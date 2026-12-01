# Documentación técnica de la configuración (`docs/`)

[← Volver al README principal](../README.md)

Esta carpeta reúne **sub-READMEs técnicos** pensados para verse directamente en GitHub sin sobrecargar la portada del repositorio. Cada documento explica **qué hace cada bloque** y **cómo está implementado internamente** (decisiones de diseño, flujos, resolución de conflictos y cómo extenderlo).

---

## Índice de sub-READMEs

| Documento | Qué cubre | Archivos clave |
| :--- | :--- | :--- |
| [Base, opciones y LazyVim Extras](./base-y-extras.md) | Arranque, centralización de extras, `options.lua`, `autocmds.lua` y escalabilidad de `plugins/` | [`init.lua`](../init.lua), [`lazyvim.json`](../lazyvim.json), [`lua/config/`](../lua/config/) |
| [Ecosistema de IA (`<leader>a`)](./ia.md) | Ollama desacoplado fuera del PTY, auto-selector en CodeCompanion y Antigravity CLI | [`lua/util/terminal.lua`](../lua/util/terminal.lua), [`lua/plugins/ai.lua`](../lua/plugins/ai.lua) |
| [Code Runner multi-lenguaje (`<leader>c`)](./code-runner.md) | Ejecutor flotante para archivos sueltos y proyectos (`<leader>cr`/`cp`), limpieza y convivencia con LSP | [`lua/util/runner.lua`](../lua/util/runner.lua), [`lua/config/keymaps.lua`](../lua/config/keymaps.lua) |
| [Sistema dual de Markdown (`<leader>M`)](./markdown.md) | Render en buffer (`render-markdown.nvim`) y preview flotante con `glow` + `chafa` | [`lua/plugins/markdown.lua`](../lua/plugins/markdown.lua), [`lua/util/markdown_preview.lua`](../lua/util/markdown_preview.lua) |
| [TUIs y helpers de terminal (`<leader>o`)](./tuis-y-terminal.md) | Wrappers `vsplit`/`float`, Lazydocker, Lazysql y `cd` automático con Lazyworktree | [`lua/util/terminal.lua`](../lua/util/terminal.lua), [`lua/config/keymaps.lua`](../lua/config/keymaps.lua) |
| [Editor, Telescope y atajos (`<leader>p`, `<leader>g`, `<leader>r`)](./editor-y-atajos.md) | Telescope, Aerial, Todo-comments, Yanky, Which-key y resolución de colisiones | [`lua/plugins/editor.lua`](../lua/plugins/editor.lua), [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua) |

---

## Convención para futuras configuraciones (también para `agy`)

Para mantener la arquitectura escalable cuando agregues plugins, lenguajes o utilidades nuevas:

### 1. Dónde va cada cosa

| Si vas a agregar… | Dónde colocarlo | Por qué |
| :--- | :--- | :--- |
| Un extra oficial de LazyVim (lenguaje, DAP, linter, test) | [`lazyvim.json`](../lazyvim.json) (vía `:LazyExtras`) | Mantiene una sola fuente de verdad y respeta las prioridades internas de LazyVim (`xtras.lua`). |
| Una opción global (`vim.opt` / `vim.g`) | [`lua/config/options.lua`](../lua/config/options.lua) | Solo se escriben diferencias reales frente a los defaults de LazyVim/Neovim. |
| Un autocmd propio | [`lua/config/autocmds.lua`](../lua/config/autocmds.lua) | Usar augroup con prefijo `user_` para no pisar grupos `lazyvim_*`. |
| Lógica Lua propia (ventanas flotantes, jobs, probes, scripts) | Nuevo módulo o función en [`lua/util/`](../lua/util/) | Mantiene [`keymaps.lua`](../lua/config/keymaps.lua) declarativo, corto y reutilizable. |
| Un plugin nuevo o override de spec | Archivo de dominio en [`lua/plugins/`](../lua/plugins/) | Agrupado por área (`ai.lua`, `markdown.lua`, `editor.lua`, etc.) con lazy-loading (`cmd`, `ft`, `keys`, `event`). |
| Un atajo global que llama a un módulo propio | [`lua/config/keymaps.lua`](../lua/config/keymaps.lua) | Si el atajo pertenece a un plugin lazy-loaded, va en la tabla `keys` del spec en `lua/plugins/`. |

### 2. Prefijos reservados y libres

| Prefijo | Dueño actual | Estado |
| :--- | :--- | :--- |
| `<leader>a` | IA (Antigravity, Ollama, CodeCompanion) | Reservado (registrado en `which-key.lua`) |
| `<leader>o` | Open / TUIs externos (`lazydocker`, `lazysql`, `lazyworktree`) | Reservado (libera `<leader>l` para `:Lazy`) |
| `<leader>M` | Markdown (`glow-chafa`, `glow -t`, `render-markdown.nvim`) | Reservado |
| `<leader>c` | Código / LSP + Code Runner (`<leader>cr`, `<leader>cE`, `<leader>cp`, `<leader>cP`, `<leader>cN`) | Compartido con LazyVim LSP (`<leader>ca`/`<leader>cc` libres) |
| `<leader>p` | Telescope (`pp`, `pe`, `pf`, `ph`, `pb`) | Reservado (Yanky movido a `<leader>sy`) |
| `<leader>r` | Config (`<leader>rp` abre/crea specs en `lua/plugins/`) | Reservado |
| `<leader>g` | Git (LazyVim + Telescope `gs`/`gc`/`gR` + `gw` Lazyworktree) | Compartido con LazyVim Git |

### 3. Checklist al sumar una nueva configuración

1. Ubicar el código en la capa correcta (`lazyvim.json`, `lua/util/`, `lua/plugins/` o `lua/config/`).
2. Verificar que el nuevo atajo no colisione con LazyVim ni con los prefijos reservados; si crea un prefijo nuevo, declararlo en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua).
3. Documentar el *qué* y el *cómo* en el sub-README correspondiente de [`docs/`](./) (o crear uno nuevo y enlazarlo aquí y en [`README.md`](../README.md)).
4. Ejecutar verificación básica en Neovim (`luajit -bl` y arranque `--headless` sin mensajes de error ni warnings en `which-key`).
