# Code Runner multi-lenguaje (`<leader>c`)

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

El ejecutor de código permite compilar (cuando corresponde) y correr tanto **archivos sueltos** como **proyectos completos** en una ventana flotante centrada, limpiando automáticamente cualquier artefacto temporal generado.

Toda la implementación está encapsulada en [`lua/util/runner.lua`](../lua/util/runner.lua) y se mapea en [`lua/config/keymaps.lua`](../lua/config/keymaps.lua).

---

## 1. Atajos disponibles

| Atajo | Modo | Ámbito | Acción |
| :--- | :--- | :--- | :--- |
| `<leader>cr` | Normal | Archivo suelto | Compila (si aplica) y ejecuta el archivo actual en ventana flotante |
| `<leader>cE` | Normal | Archivo suelto | Pide argumentos (`vim.fn.input`), compila y ejecuta el archivo actual |
| `<leader>cp` | Normal | Proyecto | Detecta el proyecto desde el buffer/cwd actual, compila y ejecuta desde su raíz |
| `<leader>cP` | Normal | Proyecto | Detecta el proyecto, pide argumentos y ejecuta desde su raíz |
| `<leader>cN` | Normal | LSP Rename | Renombrar símbolo (`vim.lsp.buf.rename`) en buffers con runner de archivo configurado |

Dentro de la ventana flotante del ejecutor (en modo normal): `<CR>`, `q` o `<Esc>` llaman a `M.close()` y cierran el runner limpiando recursos.

---

## 2. Archivos sueltos soportados (`M.runners` — `<leader>cr` / `<leader>cE`)

| `filetype` | Título | Limpieza temporal | Compilación (`build`) | Ejecución (`run`) |
| :--- | :--- | :--- | :--- | :--- |
| `cpp` | `C++ (g++)` | `uses_temp_bin` (`.out.tmp`) | `g++ -std=c++17 -Wall -Wextra <file> -o <bin>` | `<bin> [args]` |
| `c` | `C (gcc)` | `uses_temp_bin` (`.out.tmp`) | `gcc -Wall -Wextra <file> -o <bin>` | `<bin> [args]` |
| `python` | `Python` | — | — | `python3 <file> [args]` |
| `rust` | `Rust (rustc)` | `uses_temp_bin` (`.out.tmp`) | `rustc <file> -o <bin>` | `<bin> [args]` |
| `javascript` | `JavaScript (node)` | — | — | `node <file> [args]` |
| `sh` | `Bash` | — | — | `bash <file> [args]` |
| `java` | `Java (javac)` | `uses_temp_dir` (`.class`) | `javac -d <temp_dir> <file>` | `java -cp <temp_dir> <pkg.Class> [args]` |
| `asm` / `gas` | `Assembly (GAS)` | `uses_temp_dir` (`.o` + binario) | `as + ld` (`_start`), `gcc -x assembler -no-pie` (`main`) o `gcc -x assembler-with-cpp` (`.S`) | `<temp_dir>/prog [args]` |

---

## 3. Detección y ejecución de proyectos (`<leader>cp` / `<leader>cP`)

`M.detect_project(start_path, ft)` camina hacia arriba desde el archivo actual (o `cwd`) deteniéndose al evaluar una raíz con `.git` o antes de cruzar `$HOME` / `/`, evaluando cada nivel en este orden de prioridad:

1. **Java Maven (`pom.xml` + `mvn`)**:
   - Si detecta `spring-boot-maven-plugin`: `mvn spring-boot:run`.
   - Si detecta `exec-maven-plugin`: `mvn -q compile` y `mvn -q exec:java`.
   - Si no (ej. `maven-jar-plugin` con `<mainClass>`): compila con `mvn -q compile` y ejecuta `java -cp target/classes <mainClass>` desde la raíz del proyecto (resolviendo classpath de dependencias compile/runtime en un directorio temporal si existen). Si falta `<mainClass>`, busca clases con `main` en `src/main/java` (o compila solo si no hay `main`).
2. **Java Gradle (`./gradlew` o `build.gradle*` + `gradle`)**: ejecuta `run` (`--args=...` con `<leader>cP`).
3. **Rust Cargo (`Cargo.toml` + `cargo`)**: `cargo build` y `cargo run -q`.
4. **C / C++ CMake (`CMakeLists.txt` + `cmake`)**: configura en `build/`, compila el target de `add_executable` (con `vim.ui.select` si hay varios) y ejecuta el binario resultante.
5. **Makefile (`Makefile` / `makefile` / `GNUmakefile` + `make`)**: `make run` si existe target `run:`, o solo compilación (`make`) si no existe.
6. **Python (`pyproject.toml`, `requirements.txt`, `setup.py`, `.venv` o `venv`)**: selecciona `$VIRTUAL_ENV`, `.venv`, `venv` o `python3` y ejecuta el entrypoint (`__main__` del archivo actual, `main.py`, `app.py` o `__main__.py`).
7. **Node.js (`package.json`)**: `npm start`, `npm run dev` o `node <main>`.
8. **Java proyecto plano sin Maven/Gradle (`src/main/java`, `src/`, `.project` o `.idea`)**: cuando estás en un archivo `.java`, compila todos los `.java` del árbol en un `temp_dir` (descartando todos los `.class` al salir) y ejecuta la clase `main` elegida incluyendo `resources/` en el classpath si existe.

### Comportamiento en proyectos (`M.run_project`)

- **Directorio de trabajo (`cwd`):** siempre usa `project_root` (fundamental cuando los proyectos leen rutas relativas como `config/*.properties`).
- **Guardado automático:** guarda todos los buffers modificados cargados dentro de `project_root`.
- **Múltiples entrypoints:** si un proyecto tiene varios targets (CMake) o múltiples clases con `main` (Java), abre `vim.ui.select` antes de pedir argumentos y ejecutar.

---

## 4. Cómo funciona por dentro

### A. Limpieza doble de temporales (`uses_temp_bin` y `uses_temp_dir`)

- Antes de abrir una ventana flotante llama a `M.close()`, evitando procesos superpuestos.
- Para archivos sueltos compilados crea `<dir>/.<stem>.out.tmp` (`uses_temp_bin`) o un directorio temporal vía `vim.fn.tempname()` (`uses_temp_dir`, para `.class` de Java, `.o`/binario de ASM y `classpath.txt` de Maven).
- El script Bash registra `trap cleanup EXIT INT TERM HUP`, y Neovim ejecuta `cleanup_runner_resources` tanto en `on_exit` de `jobstart` como en `BufWipeout` (`once = true`).
- Cuando un proyecto es de solo compilación (`runner.run == nil`, como `make` sin target `run` o CMake sin ejecutables), el runner muestra el resultado de la compilación sin intentar ejecutar un binario inexistente.

### B. Convivencia con `<leader>cr` del LSP (`M.setup_lsp_keymaps`)

En LazyVim, los servidores LSP con soporte de `textDocument/rename` mapean `<leader>cr` al adjuntarse al buffer, lo que pisaría al Code Runner. Para resolverlo sin perder ninguna función:

1. Registra con `snacks.keymap.set` (usando `enabled = has_runner` para buffers cuyo `filetype` está en `M.runners`):
   - `<leader>cr` (`lsp = {}`) → `M.run()`
   - `<leader>cN` (`lsp = { method = "textDocument/rename" }`) → `vim.lsp.buf.rename`
2. Registra además un autocmd `LspAttach` en el grupo `user_code_runner_lsp` como respaldo buffer-local si `snacks.keymap` no estuviera disponible.
3. `<leader>cp` y `<leader>cP` no colisionan con ninguno de los extras habilitados en `lazyvim.json`.

---

## Cómo agregar un nuevo lenguaje suelto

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
