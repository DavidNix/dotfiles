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
    prompt = [[Run the builder from the target worktree. Load any required external skills yourself
and include their relevant guidance in the brief (for example, write-go for Go work).
Keep secrets out of the brief. Handle commands that need approval and verify the result locally.]],
    agents = {
      agy {
        name = "orchestrator",
        model = "gemini-pro-orchestrator-neon",
        mode = "auto",
        concurrency = "exclusive",
        instructions = [[This is a headless build. Work inside the current worktree using the native
file search, read and edit tools. Use the skill guidance supplied in the brief. Do not
open home-directory skills, external symlink targets, other worktrees or Git internals.
If essential context is outside the worktree or a command needs approval, leave that
step to the parent, continue independent work and report the specific gap.]],
      },
    },
  },
}
