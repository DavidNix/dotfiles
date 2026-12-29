return function(opts)
  check_options(opts, {
    name = "string", model = "string", effort = "string", sandbox = "string",
    instructions = "string", concurrency = "string",
  })
  local sandbox = opts.sandbox or "read-only"
  assert(sandbox == "read-only" or sandbox == "workspace-write")
  local flags = (opts.model and " --model {model}" or "")
             .. (opts.effort and " --effort " .. opts.effort or "")
  local base = "codex exec --color never --sandbox " .. sandbox
  return {
    name = opts.name,
    model = opts.model,
    command = base .. flags .. " --json -",
    resume = base .. " resume" .. flags .. " --json {session_id} -",
    review_command = "codex exec" .. flags
      .. " --ephemeral --json --color never --sandbox read-only --skip-git-repo-check -",
    concurrency = opts.concurrency or (sandbox == "workspace-write" and "exclusive" or "parallel"),
    instructions = opts.instructions,
    sample_events = {
      { type = "thread.started", thread_id = "test-1" },
      { type = "item.completed", item = { type = "agent_message", text = "ok" } },
    },
    output = function(event)
      if event.type == "thread.started" then
        return { session_id = event.thread_id }
      elseif event.type == "item.completed" and event.item.type == "agent_message" then
        return { answer = event.item.text }
      elseif event.type == "turn.failed" then
        return { error = event.error and event.error.message or "Codex turn failed" }
      elseif event.type == "turn.completed" then
        return { usage = event.usage }
      end
    end,
  }
end
