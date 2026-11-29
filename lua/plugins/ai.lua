local preferred_ollama_models = {
  "qwen3.5:9b",
  "qwen3.5:4b",
  "qwen3:1.7b",
}

local function pick_ollama_model(self)
  local choices = self and self.schema and self.schema.model and self.schema.model.choices
  if type(choices) == "function" then
    local ok, resolved = pcall(choices, self)
    choices = ok and resolved or nil
  end
  if type(choices) == "table" then
    for _, model in ipairs(preferred_ollama_models) do
      if choices[model] then
        return model
      end
    end
    local first_available = next(choices)
    if first_available then
      return first_available
    end
  end
  return preferred_ollama_models[1]
end

return {
  {
    "olimorris/codecompanion.nvim",
    cmd = { "CodeCompanion", "CodeCompanionChat", "CodeCompanionActions", "CodeCompanionCmd" },
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
      "nvim-telescope/telescope.nvim",
    },
    opts = {
      -- Usaremos Ollama para todas las estrategias (chat, edición en línea y agente)
      strategies = {
        chat = { adapter = "ollama" },
        inline = { adapter = "ollama" },
        agent = { adapter = "ollama" },
      },
      adapters = {
        ollama = function()
          return require("codecompanion.adapters").extend("ollama", {
            name = "ollama",
            schema = {
              model = {
                -- Selecciona automáticamente el mejor modelo instalado en el equipo actual
                default = pick_ollama_model,
              },
            },
          })
        end,
      },
    },
    keys = {
      { "<leader>ac", "<cmd>CodeCompanionChat Toggle<cr>", mode = { "n", "v" }, desc = "Abrir Chat (CodeCompanion)" },
      { "<leader>aa", "<cmd>CodeCompanionActions<cr>", mode = { "n", "v" }, desc = "Menú de Acciones (CodeCompanion)" },
      { "<leader>ae", "<cmd>CodeCompanion<cr>", mode = "v", desc = "Editar código seleccionado (CodeCompanion)" },
    },
  },
}
