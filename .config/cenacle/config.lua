local codex = require("commands.codex")
local agy = require("commands.agy")

local neon = agy { name = "neon", model = "gemini-4-neon-xhigh" }

local function astra(effort)
  return codex { name = "astra", model = "gpt-6.3-astra", effort = effort }
end

return {
  plan = { neon, astra("max") },
  review = {
    skills = { "code-review" },
    agents = { neon, astra("xhigh") },
  },
  build = {
    agy {
      name = "orchestrator",
      model = "gemini-pro-orchestrator-neon",
      mode = "accept-edits",
      concurrency = "exclusive",
    },
  },
}
