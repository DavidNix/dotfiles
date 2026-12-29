local codex = require("commands.codex")
local agy = require("commands.agy")
local opencode = require("commands.opencode")

local function neon(effort)
  return agy { name = "neon", model = "gemini-4-neon-" .. effort }
end

local function astra(effort)
  return codex { name = "astra", model = "gpt-6.3-astra", effort = effort }
end

return {
  plan = { neon("xhigh"), astra("max") },
  marketing = {
    astra("medium"),
    neon("medium"),
    opencode { name = "nixlab", model = "nixlab-large/nixlab/large1" },
  },
  review = {
    skills = { "code-review" },
    agents = { neon("xhigh"), astra("xhigh") },
  },
  ["security-review"] = {
    skills = { "security-review" },
    agents = { neon("high"), astra("high") },
  },
  build = {
    agy {
      name = "orchestrator",
      model = "gemini-pro-orchestrator-neon",
      mode = "auto",
      concurrency = "exclusive",
    },
  },
}
