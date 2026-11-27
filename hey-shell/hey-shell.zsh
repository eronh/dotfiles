# hey-shell.zsh: zsh front end for hey-shell.
# The prompt, the context and the claude flags live in the `hey-shell` script next
# to this file; this file only adds the `hey` command and the Ctrl+G key binding.
#
# Install: keep this file next to `hey-shell` (chmod +x hey-shell) and add to ~/.zshrc:
#   source /path/to/hey-shell/hey-shell.zsh
#
# Usage:
#   Type a request at the prompt (git undo last 3 local commits), press Ctrl+G.
#   The line is replaced by the command; nothing runs until you press Enter.
#   Or:  hey "restore all staged files"     |     git status | hey "unstage the .env files"

: ${HEY_SHELL_KEY:='^G'}   # key that triggers the widget

# Path of the core script, next to this file (symlinks resolved).
_hey_shell_bin=${${(%):-%x}:A:h}/hey-shell

setopt interactive_comments   # lets "# WARNING: ..." comments sit harmlessly on the line

hey() {
  "$_hey_shell_bin" --shell "zsh $ZSH_VERSION" "$@"
}

# Ctrl+G: replace the typed request with the generated command (does not run it).
_hey_shell_widget() {
  local request=$BUFFER
  [[ -z ${request// } ]] && return

  zle -M "asking Claude…"
  zle -R

  local cmd
  if cmd=$(hey "$request" </dev/null 2>/dev/null) && [[ -n $cmd ]]; then
    # Keep your request in history (↑ brings it back): verbatim (-r) and on one line,
    # so no part of it sits outside the comment.
    print -rs -- "# hey: ${request//$'\n'/ }"
    BUFFER=$cmd
    zle -M ""
  else
    zle -M "hey-shell: no answer. Run: hey \"$request\" to see why"
  fi
  CURSOR=${#BUFFER}
  zle -R
}

zle -N _hey_shell_widget
bindkey "$HEY_SHELL_KEY" _hey_shell_widget
