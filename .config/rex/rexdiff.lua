-- The toggle module is generated locally by mise run rex-plugins.
local installed, toggle = pcall(require, "rexdiff_toggle")
if installed then
    toggle({ key = "ctrl+;" })
end
