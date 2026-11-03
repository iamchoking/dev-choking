#!/bin/bash

# alias rm='rm -rf' # can you handle this power?
alias eb='gedit ~/.bashrc'
alias sb='source ~/.bashrc'
alias agi='sudo apt-get install'

alias xo='xdg-open'

alias gs='git status'
alias gp='git pull'

alias cr='codex resume'
alias cra='codex resume --all'

# Use gedit for external editing; wait until the document is closed.
export VISUAL="gedit --wait"
export EDITOR="$VISUAL"

