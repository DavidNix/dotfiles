#!/bin/zsh

relink_dotfile() {
    local src=$1 dest=$2
    # ln would put the link inside a real directory. Move it aside intact.
    if [[ -d "$dest" && ! -L "$dest" ]]; then
        local backup
        backup=$(mktemp -d "$dest.before-dotfiles.XXXXXX")
        mv "$dest" "$backup/"
    fi
    ln -sfn "$src" "$dest"
}
