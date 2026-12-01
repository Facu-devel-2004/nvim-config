# Configuración de Neovim (LazyVim)

Configuración modular de Neovim basada en [LazyVim](https://github.com/LazyVim/LazyVim), organizada en **3 capas** para que siga siendo simple y escalable a medida que crece:

1. **[`lua/config/`](lua/config/)** — Arranque de `lazy.nvim`, opciones que difieren de LazyVim, autocmds propios y mapeos declarativos.
2. **[`lua/util/`](lua/util/)** — Módulos Lua propios y reutilizables (terminales/TUIs, Ollama desacoplado, Code Runner flotante, preview de Markdown).
3. **[`lua/plugins/`](lua/plugins/)** — Specs de plugins para `lazy.nvim` agrupados por dominio funcional.

---

## Documentación detallada (Sub-READMEs)

Para mantener esta portada limpia en GitHub, cada área tiene su propio sub-README técnico en [`docs/`](docs/README.md) con el **qué hace** y el **cómo está implementado por dentro**:

| Sub-README | Contenido |
| :--- | :--- |
| [Índice y convenciones (`docs/README.md`)](docs/README.md) | Mapa de documentación y guía para agregar nuevas configs |
| [Base, opciones y Extras](docs/base-y-extras.md) | Cadena de arranque, 20 LazyVim Extras en `lazyvim.json`, diffs de `options.lua` y `autocmds.lua` |
| [Ecosistema de IA (`<leader>a`)](docs/ia.md) | Ollama desacoplado fuera del PTY, auto-selector en CodeCompanion y Antigravity CLI (`agy`) |
| [Code Runner multi-lenguaje (`<leader>c`)](docs/code-runner.md) | Ejecutor flotante para archivos (`cpp`, `c`, `python`, `rust`, `java`, `asm`, `js`, `sh`) y proyectos (`<leader>cp`) |
| [Sistema dual de Markdown (`<leader>M`)](docs/markdown.md) | Renderizado en vivo (`render-markdown.nvim`) + preview flotante con `glow` y `chafa` |
| [TUIs y terminal (`<leader>o`)](docs/tuis-y-terminal.md) | Helpers `vsplit`/`float`, Lazydocker, Lazysql y cambio de cwd con Lazyworktree |
| [Editor, Telescope y atajos](docs/editor-y-atajos.md) | Telescope, Aerial, Todo-comments, Yanky, Which-key y resolución de colisiones con LazyVim |

---

## Estructura del repositorio

```text
~/.config/nvim/
├── init.lua                      # Punto de entrada: carga config.lazy
├── lazyvim.json                  # Fuente única de verdad para los 20 LazyVim Extras (:LazyExtras)
├── lazy-lock.json                # Versiones fijadas (lockfile) de los plugins instalados
├── stylua.toml                   # Formato de código Lua (2 espacios, ancho máximo 120)
├── .neoconf.json                 # Configuración de neoconf / lua_ls
├── README.md                     # Portada general del repositorio
├── plugins_instalados.md         # Notas de referencia previas
├── LICENSE
├── docs/                         # Sub-READMEs técnicos visibles en GitHub
│   ├── README.md                 # Índice y guía de convenciones para escalar
│   ├── base-y-extras.md
│   ├── ia.md
│   ├── code-runner.md
│   ├── markdown.md
│   ├── tuis-y-terminal.md
│   └── editor-y-atajos.md
└── lua/
    ├── config/
    │   ├── lazy.lua              # Bootstrap de lazy.nvim e imports (LazyVim + plugins)
    │   ├── options.lua           # Solo diferencias reales frente a defaults de LazyVim/Neovim
    │   ├── autocmds.lua          # Autocmds propios (prefijo user_*, sin duplicar defaults)
    │   └── keymaps.lua           # Atajos globales declarativos que delegan en lua/util/*
    │
    ├── util/
    │   ├── terminal.lua          # Helpers vsplit/float + Ollama desacoplado, agy, lazydocker, lazysql y lazyworktree
    │   ├── runner.lua            # Code Runner flotante (archivos sueltos + detección de proyectos) y convivencia LSP
    │   └── markdown_preview.lua  # Vista previa flotante de Markdown e imágenes con glow + chafa
    │
    └── plugins/
        ├── ai.lua                # codecompanion.nvim con auto-selector de modelo Ollama bajo <leader>a
        ├── markdown.lua          # render-markdown.nvim con lazy-loading por filetype/keymap
        ├── editor.lua            # telescope.nvim, aerial.nvim, todo-comments.nvim, override snacks <leader>gs y yanky.nvim
        └── which-key.lua         # Registro de grupos propios (<leader>a, <leader>o, <leader>M, <leader>p, <leader>r)
```

> **Nota técnica sobre escalabilidad de `lua/plugins/`:**
> `lazy.nvim` con `{ import = "plugins" }` **no escanea subcarpetas automáticamente**. Si en el futuro esta carpeta supera ~40 specs y decidís dividirla en subdirectorios (por ejemplo `lua/plugins/lang/`, `lua/plugins/ai/`, `lua/plugins/ui/`), solo tenés que declarar `{ import = "plugins.lang" }`, `{ import = "plugins.ai" }`, etc. dentro de `spec` en [`lua/config/lazy.lua`](lua/config/lazy.lua). Mientras tanto, agrupar por dominio en archivos planos dentro de `lua/plugins/` mantiene la configuración simple y ordenada.

---

## Cómo escalar esta config (y trabajar con `agy`)

Al pedirle una nueva integración a `agy` (o hacerla manualmente), seguí las reglas documentadas en [`docs/README.md`](docs/README.md):
- Extras oficiales → [`lazyvim.json`](lazyvim.json) (`:LazyExtras`).
- Lógica Lua propia → [`lua/util/`](lua/util/) (no en `keymaps.lua`).
- Specs de plugins → archivo de dominio en [`lua/plugins/`](lua/plugins/) con lazy-loading.
- Documentar qué se agregó y cómo funciona en [`docs/`](docs/README.md), respetando los prefijos reservados (`<leader>a`, `<leader>o`, `<leader>M`, `<leader>c`, `<leader>p`, `<leader>r`).

---

## Resumen rápido

### LazyVim Extras activos ([`lazyvim.json`](lazyvim.json))

- **Lenguajes:** `lang.clangd`, `lang.cmake`, `lang.docker`, `lang.java`, `lang.json`, `lang.python`, `lang.rust`, `lang.sql`, `lang.tailwind`, `lang.typescript`
- **Linting y formateo:** `linting.eslint`, `formatting.prettier`
- **Debugging y testing:** `dap.core`, `dap.nlua`, `test.core`
- **Edición, navegación y utilidades:** `coding.neogen`, `coding.yanky`, `editor.aerial`, `editor.harpoon2`, `util.mini-hipatterns`

### Atajos de teclado personalizados

<details>
<summary>Ver tabla completa de atajos personalizados</summary>

#### IA (`<leader>a`)

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>ag` | Normal | Abrir Antigravity CLI (`agy`) en split vertical |
| `<leader>aG` | Normal | Continuar último chat de Antigravity (`agy -c`) |
| `<leader>a1` | Normal | Abrir Ollama con `qwen3.5:4b` |
| `<leader>a2` | Normal | Abrir Ollama con `qwen3.5:9b` |
| `<leader>a3` | Normal | Abrir Ollama con `qwen3:1.7b` |
| `<leader>ac` | Normal / Visual | Abrir o cerrar chat de CodeCompanion |
| `<leader>aa` | Normal / Visual | Menú de acciones de CodeCompanion |
| `<leader>ae` | Visual | Editar código seleccionado con CodeCompanion |

#### Open / TUIs (`<leader>o`) y Git Worktrees

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>od` / `<leader>oD` | Normal | Abrir `lazydocker` (Flotante / Vertical) |
| `<leader>os` / `<leader>oS` | Normal | Abrir `lazysql` (Flotante / Vertical) |
| `<leader>ow` / `<leader>oW` | Normal | Abrir `lazyworktree` (Flotante / Vertical) |
| `<leader>gw` | Normal | Abrir `lazyworktree` (atajo bajo grupo Git) |

#### Markdown (`<leader>M`)

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>Mv` | Normal | Alternar vista previa flotante (`glow + chafa`) |
| `<leader>Mg` | Normal | Abrir explorador interactivo `glow -t` |
| `<leader>Mr` | Normal | Activar/desactivar `render-markdown.nvim` en el buffer |

#### Code Runner (`<leader>c`)

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>cr` | Normal | Compilar (si aplica) y ejecutar archivo actual en ventana flotante |
| `<leader>cE` | Normal | Compilar y ejecutar archivo actual pidiendo argumentos |
| `<leader>cp` | Normal | Detectar proyecto y compilar/ejecutar desde su raíz en ventana flotante |
| `<leader>cP` | Normal | Detectar proyecto y compilar/ejecutar pidiendo argumentos |
| `<leader>cN` | Normal | Renombrar símbolo (LSP Rename) en buffers con runner configurado |

#### Telescope, Yanky y Terminal

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>pp` | Normal | Telescope: archivos de Git (incluyendo untracked) |
| `<leader>pe` | Normal | Telescope: buffers abiertos |
| `<leader>pf` | Normal | Telescope: buscar archivos |
| `<leader>ph` | Normal | Telescope: tags de ayuda |
| `<leader>pb` | Normal | Telescope: explorador de archivos en el directorio del buffer |
| `<leader>gs` | Normal | Telescope: `git status` |
| `<leader>gc` | Normal | Telescope: historial de commits del buffer actual |
| `<leader>gR` | Normal | Telescope: ramas de Git (`git_branches`) |
| `<leader>rp` | Normal | Telescope: buscar/crear specs en `lua/plugins/` (`<C-y>` crea nuevo archivo) |
| `<leader>sy` | Normal / Visual | Abrir historial de Yanky |
| `<Esc><Esc>` | Terminal | Salir de modo terminal a modo normal |

</details>

### Dependencias externas del sistema (según la herramienta usada)

- **IA local / CLI:** `ollama`, `agy` (Antigravity CLI)
- **TUIs:** `lazydocker`, `lazysql`, `lazyworktree`
- **Vista previa Markdown:** `glow`, `chafa`, script `glow-chafa` en `~/.local/bin/`
- **Code Runner:** compiladores/intérpretes y herramientas según lenguaje/proyecto (`g++`, `gcc`, `python3`, `rustc`, `cargo`, `javac`, `java`, `mvn`, `as`, `ld`, `cmake`, `make`, `node`, `bash`)
- **Telescope FZF:** `make` (y toolchain C para compilar `telescope-fzf-native.nvim`)
