return function(opts)
  check_options(opts, {
    name = "string", model = "string", agent = "string", standalone = "boolean",
    instructions = "string", concurrency = "string",
  })
  local mode = opts.agent or "plan"
  assert(mode == "plan" or mode == "build")
  local flags = " --format json" .. (opts.model and " --model {model}" or "")
  local base = "opencode run --agent " .. mode .. (opts.standalone and " --standalone" or "") .. flags
  return {
    name = opts.name,
    model = opts.model,
    command = base,
    resume = base .. " --session {session_id}",
    review_command = "opencode run --agent plan --standalone" .. flags,
    review_files = {
      ["opencode.json"] = [[{"policies":[{"action":"tool.use","resource":"*","effect":"deny"}]}]],
    },
    concurrency = opts.concurrency or (mode == "build" and "exclusive" or "parallel"),
    instructions = opts.instructions,
    sample_events = {
      { type = "text", sessionID = "test-1", part = { text = "ok" } },
    },
    output = function(event)
      if event.type == "error" then
        local data = event.error and event.error.data
        return { error = data and data.message or "OpenCode failed" }
      elseif event.type == "text" then
        return { session_id = event.sessionID, answer = event.part.text }
      end
    end,
  }
end
