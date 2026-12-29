-- Encode a path inside both JSON and a single-quoted command argument.
local function git_permission()
  local dir = workspace and workspace.git_common_dir
  if not dir then return "" end
  local bytes = {}
  for i = 1, #dir do
    local b = dir:byte(i)
    assert(b >= 32 and b ~= 127 and b ~= 42, "unsafe Git directory for read_file")
    if b == 34 or b == 39 or b == 92 then
      bytes[i] = string.format("\\u%04x", b)
    else
      bytes[i] = dir:sub(i, i)
    end
  end
  return ',"permissions":{"allow":["read_file(.git)","read_file(' .. table.concat(bytes) .. ')"]}'
end

local function output(event)
  if type(event) ~= "table" then return { error = "Malformed Antigravity event" } end
  if event.event == "init" and event.conversation_id and event.conversation_id ~= "" then
    return { session_id = event.conversation_id }
  end
  if event.event ~= "result" then return end
  local r = event.result
  if type(r) ~= "table" then return { error = "Antigravity sent a malformed result" } end

  -- Headless approval requests can fail even on SUCCESS with exit code 0.
  local status = r.status or "unknown status"
  local reason = r.error
  if type(reason) == "table" then reason = reason.message end
  if type(reason) ~= "string" or reason == "" then reason = nil end
  local denied = {}
  for _, item in ipairs(r.denied_actions or {}) do
    if #denied == 4 then
      table.insert(denied, "and " .. (#r.denied_actions - 4) .. " more")
      break
    end
    local action = item.action or "tool"
    if item.display_name then action = action .. " (" .. item.display_name .. ")" end
    table.insert(denied, action)
  end
  if #denied > 0 then
    local message = "Antigravity denied " .. table.concat(denied, ", ")
    if status ~= "SUCCESS" then message = message .. " (" .. status .. ")" end
    return { error = message .. (reason and ": " .. reason or "") }
  end
  if status ~= "SUCCESS" then
    if status == "WAITING" then reason = reason or "headless runs cannot answer approval prompts" end
    if status == "TIMEOUT" or status == "TIMED_OUT" then
      reason = reason or "check the CLI's --print-timeout and retry the turn"
    end
    return { error = "Antigravity " .. status .. (reason and ": " .. reason or "") }
  end
  if not r.response or r.response == "" then
    return { error = "Antigravity returned an empty response (SUCCESS). "
      .. (reason or "Check stderr and headless tool permissions.") }
  end
  local id = r.conversation_id
  if id == "" then id = nil end
  return { session_id = id, answer = r.response, usage = r.usage }
end

return function(opts)
  check_options(opts, {
    name = "string", model = "string", mode = "string",
    instructions = "string", concurrency = "string",
  })
  local mode = opts.mode or "plan"
  assert(mode == "plan" or mode == "auto" or mode == "accept-edits")
  local base = "agy" .. (opts.model and " --model {model}" or "")
    .. " --input-format stream-json --output-format stream-json"
  local plan = base .. " --mode plan --sandbox"
  local settings = [[ --settings '{"toolPermission":"proceed-in-sandbox"]] .. git_permission() .. "}'"
  local command
  if mode == "plan" then
    command = plan .. settings
  else
    command = base .. " --disable-slash-commands --mode " .. mode .. " --sandbox" .. settings
  end
  return {
    name = opts.name,
    model = opts.model,
    command = command,
    resume = command .. " --conversation {session_id}",
    review_command = plan,
    concurrency = opts.concurrency or (mode == "plan" and "parallel" or "exclusive"),
    instructions = opts.instructions,
    input = function(prompt)
      return { event = "user", message = { content = prompt } }
    end,
    sample_events = {
      { event = "init", conversation_id = "test-1" },
      { event = "result", result = { status = "SUCCESS", response = "ok" } },
    },
    output = output,
  }
end
