# hey-shell.fish: fish front end for hey-shell.
# The prompt, the context and the claude flags live in the `hey-shell` script next
# to this file; this file only adds the `hey` command and the Ctrl+G key binding.
#
# Install: keep this file next to `hey-shell` (chmod +x hey-shell), then either
#   ln -s /path/to/hey-shell/hey-shell.fish ~/.config/fish/conf.d/hey-shell.fish
# or add  source /path/to/hey-shell/hey-shell.fish  to ~/.config/fish/config.fish.
# Needs fish 3.5 or later.
#
# Usage:
#   Type a request at the prompt (git undo last 3 local commits), press Ctrl+G.
#   The line is replaced by the command; nothing runs until you press Enter.
#   Or:  hey "restore all staged files"     |     git status | hey "unstage the .env files"

# Path of the core script, next to this file (symlinks resolved).
set -g __hey_shell_bin (path dirname (path resolve (status filename)))/hey-shell

function hey --description 'Turn plain English into a shell command (via Claude)'
    $__hey_shell_bin --shell "fish $FISH_VERSION" $argv
end

# Ctrl+G: replace the typed request with the generated command (does not run it).
function __hey_shell_widget
    set -l original (commandline)
    string match -qr '\S' -- $original; or return
    set -l request (string join ' ' -- $original)

    # Shown while Claude works (fish 4+ redraws right away; 3.x just waits).
    commandline -r -- "# asking Claude… $request"
    commandline -f repaint

    set -l cmd (hey $request </dev/null 2>/dev/null)
    set -l rc $status

    if test $rc -eq 0; and string match -qr '\S' -- $cmd
        # Keep your request in history (↑ brings it back). `history append` is fish 4+.
        if test (string split -f1 . -- $FISH_VERSION) -ge 4
            history append -- "# hey: $request"
        end
        commandline -r -- (string join \n -- $cmd)
    else
        commandline -r -- (string join \n -- $original)
        printf '\nhey-shell: no answer. Run: hey "%s" to see why\n' $request >&2
    end
    commandline -f end-of-buffer repaint
end

if status is-interactive
    set -q HEY_SHELL_KEY; or set -g HEY_SHELL_KEY \cg   # in fish 4 you can also write ctrl-g
    bind $HEY_SHELL_KEY __hey_shell_widget
    bind -M insert $HEY_SHELL_KEY __hey_shell_widget     # vi mode
end
