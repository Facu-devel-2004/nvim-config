# Ecosistema de IA (`<leader>a`)

[← Volver al README principal](../README.md) · [Índice de docs](./README.md)

Toda la integración de inteligencia artificial vive unificada bajo el prefijo **`<leader>a`** (registrado como grupo `ai` en [`lua/plugins/which-key.lua`](../lua/plugins/which-key.lua)). Esto sigue la convención de LazyVim y deja libres `<leader>ca` y `<leader>cc` para Code Actions y Codelens del LSP.

Incluye tres herramientas:
1. **Ollama en terminal** (`<leader>a1`, `<leader>a2`, `<leader>a3`) vía [`lua/util/terminal.lua`](../lua/util/terminal.lua).
2. **CodeCompanion** (`<leader>ac`, `<leader>aa`, `<leader>ae`) vía [`lua/plugins/ai.lua`](../lua/plugins/ai.lua).
3. **Antigravity CLI (`agy`)** (`<leader>ag`, `<leader>aG`) vía [`lua/util/terminal.lua`](../lua/util/terminal.lua).

---

## 1. Ollama en terminal (`open_ollama`)

### Por qué se cambió el diseño original

Antes, cada atajo ejecutaba `bash -c 'ollama serve &> /dev/null & sleep 2; ollama run ...'` dentro del mismo `term` de Neovim:
- `ollama serve` y `llama-server` heredaban el mismo PTY que el chat de `ollama run`, provocando que logs del servidor se superpusieran sobre el texto de la conversación.
- Siempre esperaba 2 segundos fijos, incluso cuando el servidor ya estaba activo (por ejemplo en sistemas con `systemd` o en otra terminal).

### Cómo funciona por dentro ([`lua/util/terminal.lua`](../lua/util/terminal.lua))

```mermaid
flowchart TD
  Start["Atajo Ollama (<leader>a1 / a2 / a3)"] --> CheckBin{"Existe binario ollama?"}
  CheckBin -- "No" --> ErrBin["vim.notify ERROR"]
  CheckBin -- "Si" --> Probe1["check_tcp_open via vim.uv.new_tcp"]
  Probe1 -- "Puerto activo" --> Launch["open_vsplit: ollama run modelo"]
  Probe1 -- "Puerto cerrado" --> Spawn["jobstart detach=true: exec ollama serve sin PTY"]
  Spawn --> Poll["Polling vim.defer_fn cada 200ms (max 25 = 5s)"]
  Poll -- "Puerto listo" --> Launch
  Poll -- "Agotado" --> ErrTimeout["vim.notify ERROR con host:port"]
```

Detalles técnicos de la implementación:
- **`get_ollama_endpoint()`**: lee `OLLAMA_HOST`; si no está definido usa `127.0.0.1:11434`. Limpia esquema (`http://`/`https://`) y rutas, soporta IPv4, IPv6 (`[::1]:11434`) y normaliza `localhost` / `0.0.0.0` a `127.0.0.1` para `uv.tcp_connect`.
- **`check_tcp_open(host, port, callback)`**: abre un socket `uv.new_tcp()` no bloqueante envuelto en `pcall`, cierra el handle exactamente una vez y entrega el resultado en `vim.schedule`. También se expone como `M.is_ollama_running(callback)`.
- **Aislamiento total del PTY**: cuando hace falta arrancar el servidor, usa:
  ```lua
  vim.fn.jobstart({ "sh", "-c", "exec ollama serve </dev/null >/dev/null 2>&1" }, { detach = true })
  ```
  Así `ollama serve` corre fuera del grupo de procesos/PTY del `vsplit`, no ensucia la UI ni muere al cerrar el chat, y queda disponible para sesiones posteriores o para CodeCompanion.
- **Escapado seguro**: la ventana vertical ejecuta únicamente `"ollama run " .. vim.fn.shellescape(model)`.

### Atajos de Ollama

| Atajo | Modo | Modelo | Entorno pensado |
| :--- | :--- | :--- | :--- |
| `<leader>a1` | Normal | `qwen3.5:4b` | PC personal |
| `<leader>a2` | Normal | `qwen3.5:9b` | PC personal |
| `<leader>a3` | Normal | `qwen3:1.7b` | Tablet / equipos ligeros |

---

## 2. CodeCompanion con auto-selector de modelo ([`lua/plugins/ai.lua`](../lua/plugins/ai.lua))

### Qué hace

Configura `olimorris/codecompanion.nvim` usando el adaptador `ollama` para las tres estrategias (`chat`, `inline` y `agent`), con lazy-loading por comandos (`CodeCompanion`, `CodeCompanionChat`, `CodeCompanionActions`, `CodeCompanionCmd`) y atajos bajo `<leader>a`.

### Cómo funciona la selección automática (`pick_ollama_model`)

En lugar de fijar un único string de modelo (que fallaría en la tablet si no tiene `qwen3.5:9b`, o usaría uno chico en el PC), [`lua/plugins/ai.lua`](../lua/plugins/ai.lua) define una lista ordenada por prioridad y un selector dinámico asignado a `schema.model.default`:

```lua
local preferred_ollama_models = {
  "qwen3.5:9b",
  "qwen3.5:4b",
  "qwen3:1.7b",
}
```

1. Al resolver el adaptador `ollama`, `pick_ollama_model(self)` consulta `self.schema.model.choices` (invocándola de forma segura con `pcall` si es función).
2. Recorre `preferred_ollama_models` en orden y devuelve el primer modelo presente en el servidor Ollama local.
3. Si ninguno de la lista está instalado pero existe algún otro modelo en Ollama, toma `next(choices)`.
4. Si Ollama no responde en ese instante, devuelve `"qwen3.5:9b"` como fallback.

> **Nota sobre dependencias:** se quitó `stevearc/dressing.nvim` porque está archivado y `snacks.nvim` (incluido en LazyVim) ya provee `vim.ui.select` y `vim.ui.input`.

### Atajos de CodeCompanion

| Atajo | Modo | Comando |
| :--- | :--- | :--- |
| `<leader>ac` | Normal / Visual | `CodeCompanionChat Toggle` |
| `<leader>aa` | Normal / Visual | `CodeCompanionActions` |
| `<leader>ae` | Visual | `CodeCompanion` (edición en línea sobre la selección) |

---

## 3. Antigravity CLI (`agy`)

Implementado en `M.open_antigravity(opts)` dentro de [`lua/util/terminal.lua`](../lua/util/terminal.lua):
- Busca `agy` en `PATH` (`vim.fn.executable("agy") == 1`) y, si no aparece ahí, recurre a `~/.local/bin/agy`.
- Si `opts.continue` es `true`, añade `-c` para retomar la conversación anterior.

| Atajo | Modo | Acción |
| :--- | :--- | :--- |
| `<leader>ag` | Normal | Abre `agy` en división vertical |
| `<leader>aG` | Normal | Abre `agy -c` (continuar chat anterior) |

---

## Cómo extender este módulo

- **Agregar otro modelo a Ollama (terminal):** añadí un `vim.keymap.set("n", "<leader>a4", function() terminal.open_ollama("<nombre:tag>") end, { desc = "..." })` en [`lua/config/keymaps.lua`](../lua/config/keymaps.lua).
- **Cambiar prioridades de CodeCompanion:** editá el orden de `preferred_ollama_models` en [`lua/plugins/ai.lua`](../lua/plugins/ai.lua).
- **Sumar otro proveedor en CodeCompanion (OpenAI, Gemini, Anthropic, etc.):** agregalo dentro de `adapters` en [`lua/plugins/ai.lua`](../lua/plugins/ai.lua) sin tocar `keymaps.lua`.
