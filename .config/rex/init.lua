rex.bind("ctrl+h", "pane.focus.left")
rex.bind("ctrl+j", "pane.focus.down")
rex.bind("ctrl+k", "pane.focus.up")
rex.bind("ctrl+l", "pane.focus.right")

rex.bind([[ctrl+shift+\]], "pane.split.right")
rex.bind("ctrl+-", "pane.split.down")
rex.bind("ctrl+shift+m", "pane.zoom")

rex.bind("ctrl+g", "pane.go_to")

require("rexdiff")
