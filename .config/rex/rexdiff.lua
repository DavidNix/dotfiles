-- The toggle module is generated locally by mise run rexdiff.
local installed, toggle = pcall(require, "rexdiff_toggle")
if installed then
    toggle({ key = "ctrl+;" })
end
