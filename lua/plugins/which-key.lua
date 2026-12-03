local function remove_spec_lhs(spec, target)
  if type(spec) ~= "table" then
    return
  end
  for i = #spec, 1, -1 do
    local item = spec[i]
    if type(item) == "table" then
      if item[1] == target then
        table.remove(spec, i)
      else
        remove_spec_lhs(item, target)
      end
    end
  end
end

return {
  {
    "folke/which-key.nvim",
    opts = function(_, opts)
      opts.spec = opts.spec or {}
      remove_spec_lhs(opts.spec, "<leader>w")
      vim.list_extend(opts.spec, {
        { "<leader>a", group = "ai", mode = { "n", "v" } },
        { "<leader>o", group = "open/tuis" },
        { "<leader>M", group = "markdown" },
        { "<leader>p", group = "telescope" },
        { "<leader>r", group = "config" },
      })
    end,
  },
}
