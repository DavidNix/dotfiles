return function(opts)
  check_options(opts, { name = "string", model = "string", mode = "string", instructions = "string", concurrency = "string" })
  local mode = opts.mode or "plan"
  assert(mode == "plan" or mode == "auto" or mode == "accept-edits")
  local base = "agy" .. (opts.model and " --model {model}" or "")
    .. " --input-format stream-json --output-format stream-json --disable-slash-commands --mode " .. mode
  local policy = [[ --settings '{"permissions":{"deny":["write_file(*)","command(*)","execute_url(*)","mcp(*)"]}}']]
  return {
    name = opts.name,
    model = opts.model,
    command = base,
    resume = base .. " --conversation {session_id}",
    review_command = base .. policy,
    concurrency = opts.concurrency,
    instructions = opts.instructions,
    input = function(prompt)
      return { event = "user", message = { content = prompt } }
    end,
    sample_events = {
      { event = "init", conversation_id = "test-1" },
      { event = "result", result = { status = "SUCCESS", response = "ok" } },
    },
    output = function(event)
      if event.event == "init" then
        return { session_id = event.conversation_id }
      elseif event.event == "result" then
        local result = event.result
        if result.status ~= "SUCCESS" then
          return { error = result.error or "Antigravity failed" }
        end
        return { session_id = result.conversation_id, answer = result.response, usage = result.usage }
      end
    end,
  }
end
