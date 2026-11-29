# Code Runner multi-lenguaje (`<leader>c`)

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

El ejecutor de código permite compilar (cuando corresponde) y correr el archivo del buffer actual en una ventana flotante centrada, limpiando automáticamente cualquier binario temporal generado.

Toda la implementación está encapsulada en [`lua/util/runner.lua`](../lua/util/runner.lua) y se mapea en [`lua/config/keymaps.lua`](../lua/config/keymaps.lua).

---

## 1. Atajos disponibles

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>cr` | Normal | Compila (si aplica) y ejecuta el archivo actual en ventana flotante |
| `<leader>cE` | Normal | Pide argumentos por línea de comandos (`vim.fn.input`), compila y ejecuta |
| `<leader>cN` | Normal | Renombrar símbolo (`vim.lsp.buf.rename`) en buffers que tienen runner configurado |

Dentro de la ventana flotante del ejecutor (en modo normal): `<CR>`, `q` o `<Esc>` llaman a `M.close()` y cierran el runner limpiando recursos.

---

## 2. Lenguajes soportados actualmente (`M.runners`)

| `filetype` | Título | `uses_temp_bin` | Compilación (`build`) | Ejecución (`run`) |
| :--- | :--- | :--- | :--- | :--- |
| `cpp` | `C++ (g++)` | `true` | `g++ -std=c++17 -Wall -Wextra <file> -o <bin>` | `<bin> [args]` |
| `c` | `C (gcc)` | `true` | `gcc -Wall -Wextra <file> -o <bin>` | `<bin> [args]` |
| `python` | `Python` | `false` | — | `python3 <file> [args]` |
| `rust` | `Rust (rustc)` | `true` | `rustc <file> -o <bin>` | `<bin> [args]` |
| `javascript` | `JavaScript (node)` | `false` | — | `node <file> [args]` |
| `sh` | `Bash` | `false` | — | `bash <file> [args]` |

---

## 3. Cómo funciona por dentro

### A. Preparación y contexto (`M.run`)

1. Verifica que el buffer tenga ruta en disco (`vim.api.nvim_buf_get_name(0) ~= ""`) y que exista una entrada en `M.runners[vim.bo.filetype]`.
2. Si `opts.with_args` es `true`, solicita argumentos con `pcall(vim.fn.input, ...)` (cancelar con `<Esc>` aborta limpiamente).
3. Si el buffer tiene cambios sin guardar (`vim.bo.modified`), guarda silenciosamente con `silent! write`.
4. Construye la tabla `ctx` escapando rutas con `vim.fn.shellescape(...)` y definiendo un binario oculto en el mismo directorio (`<dir>/.<stem>.out.tmp`) cuando `uses_temp_bin = true`.

### B. Script Bash y doble limpieza de temporales (`build_runner_script`)

- Antes de abrir la nueva ventana llama a `M.close()`, evitando múltiples runners superpuestos.
- Abre un buffer scratch (`bufhidden = "wipe"`) en una ventana flotante del `80% × 75%` con borde `rounded`.
- Genera un script Bash que:
  1. Si hay binario temporal, define `cleanup()` y registra `trap cleanup EXIT INT TERM HUP`.
  2. Si `runner.build` existe, compila primero; si falla, imprime el código de salida, limpia el binario y espera `[Enter]`.
  3. Ejecuta `runner.run(ctx)`, muestra el código de salida y espera `[Enter]` para salir.
- Además del `trap` en Bash, Neovim limpia proceso y binario tanto en `on_exit` de `jobstart` como en un autocmd `BufWipeout` (`once = true`) en Lua, garantizando cero archivos `.out.tmp` huérfanos incluso si cerrás la ventana bruscamente.

### C. Convivencia con `<leader>cr` del LSP (`M.setup_lsp_keymaps`)

En LazyVim, los servidores LSP con soporte de `textDocument/rename` mapean `<leader>cr` al adjuntarse al buffer, lo que pisaría al Code Runner. Para resolverlo sin perder ninguna función:

1. Intenta registrar ambos atajos con `snacks.keymap.set` usando `enabled = has_runner` (se activa solo en buffers cuyo `filetype` está en `M.runners`):
   - `<leader>cr` (`lsp = {}`) → `M.run()`
   - `<leader>cN` (`lsp = { method = "textDocument/rename" }`) → `vim.lsp.buf.rename`
2. Registra además un autocmd `LspAttach` en el grupo `user_code_runner_lsp` que, si `snacks.keymap` no estuviera disponible, aplica los equivalentes buffer-local mediante `apply_runner_lsp_keymaps(buf)`.
3. Se eligió **`<leader>cN`** (y no `<leader>cn`) para respetar el atajo `<leader>cn` del extra `coding.neogen`.

---

## Cómo agregar un nuevo lenguaje

Editá únicamente la tabla `M.runners` en [`lua/util/runner.lua`](../lua/util/runner.lua) usando el `filetype` de Neovim como clave:

```lua
-- Ejemplo de lenguaje interpretado (Go con `go run`)
go = {
  title = "Go",
  uses_temp_bin = false,
  run = function(ctx)
    return append_args("go run " .. ctx.escaped_file, ctx.extra_args)
  end,
},
```

No hace falta tocar [`keymaps.lua`](../lua/config/keymaps.lua): tanto `<leader>cr` / `<leader>cE` como la protección frente al LSP detectan `M.runners[filetype]` dinámicamente.
