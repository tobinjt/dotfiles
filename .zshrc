# shellcheck shell=bash
# Specifying the shell like above or a #! line is a shellcheck requirement, and
# it doesn't support zsh, so I'm pretending this is bash so that presubmit
# checks succeed.
#
# Run for interactive shells.

# Pull in my settings again so that they override system settings as necessary,
# in particular on Mac OS where /etc/zprofile overwrites $PATH.
. "${HOME}/.shellrc"

# Add homebrew paths to $fpath so that completions are loaded.  Must be done
# before running compinit.
# I'm using MacOS Zsh rather than Homebrew Zsh because I don't see any advantage
# to the latter, so it doesn't include this by default.
fpath+=("/opt/homebrew/share/zsh/site-functions")

# Enable caching.
mkdir -p "${HOME}/tmp/generated/zsh-cache"
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${HOME}/tmp/generated/zsh-cache"

### Completion settings from setup wizard.
# Note: added -u to compinit because my user owns homebrew but other users need
# to use it, and compinit complains about security without -u.  I thought about
# the security aspect: if someone can put a malicious completion script on my
# machines, they can do a whole lot worse, so I don't believe it's a problem.
# Note: the first argument after matcher-list was '+' but I removed that because
# it makes completion case-sensitive.
# The following lines were added by compinstall

zstyle ':completion:*' completer _expand _complete _ignored _correct _approximate
zstyle ':completion:*' format 'Completing %d'
zstyle ':completion:*' matcher-list 'm:{[:lower:]}={[:upper:]}'
zstyle ':completion:*' max-errors 1
zstyle ':completion:*' menu select=1
zstyle ':completion:*' prompt 'Corrections (%e):'
zstyle :compinstall filename '/Users/johntobin/.zshrc'

autoload -Uz compinit
compinit -u
# End of lines added by compinstall
### Other settings from setup wizard.
# Lines configured by zsh-newuser-install
HISTFILE=~/.zsh_history
HISTSIZE=100000000000
# shellcheck disable=SC2034
SAVEHIST=100000000000
setopt appendhistory autocd nomatch
unsetopt beep
bindkey -e
# End of lines configured by zsh-newuser-install

# Custom completions.
# This generates completions based on running `run-everywhere --help`!
compdef _gnu_generic run-everywhere
compdef _gnu_generic wrap-command
# Use ssh completion for assh.
compdef assh=ssh

### Configuration from reading zshoptions(1).
# Configure cd.
setopt auto_pushd pushd_ignore_dups pushd_silent
# Configure completion.
# If I want to use bash completion stuff start with 'autoload bashcompinit'.
# Configure expansion and globbing.
# Disabling extendedglob because I don't use it enough and it breaks arguments
# like '^foo' to grep and other tools.
setopt bad_pattern
# Ignore files created by compiling Lisp or Python.
# shellcheck disable=SC2034
fignore=(.fas .fasl .lib .pyc .pyo)
# Configure history.
setopt extended_history hist_ignore_dups hist_save_no_dups hist_verify
setopt inc_append_history
# Configure input.
# Ignore lines starting with #, otherwise it's an error 'zsh: bad pattern: #'.
setopt interactivecomments
# Configure job control.
setopt nonotify

### Configure keybindings; simplified version of ~/.inputrc.
# Bind ^G to editing the command line.
autoload -U edit-command-line
zle -N edit-command-line
bindkey '^G' edit-command-line
# This makes space expand stuff so you can see what !$, !:0 etc. are.
bindkey " " magic-space
# Mappings for Ctrl-left-arrow and Ctrl-right-arrow for word moving.
# There are many more in ~/.inputrc, but I don't need them now.
bindkey "\e[1;5C" forward-word
bindkey "\e[1;5D" backward-word
# On some Apple keyboards shift-3 sends a weird pound sign, remap it to hash.
bindkey -s "£" "#"
# Convert smart quotes to real quotes.
bindkey -s "\xE2\x80\x9C" "\""
bindkey -s "\xE2\x80\x9D" "\""
bindkey -s "\xE2\x80\x98" "'"
bindkey -s "\xE2\x80\x99" "'"
# Convert non-breaking space to space.
bindkey -s "\xC2\xA0" " "
# Minus and em-dash into plain dashes.
bindkey -s "\xE2\x80\x93" "-"
bindkey -s "\xE2\x80\x94" "--"
# Ellipsis...
bindkey -s "\xE2\x80\xA6" "..."
# Bracketed paste escape characters; discard them if they're pasted into the
# shell.
bindkey -s "\e[200~" ""
bindkey -s "\e[201~" ""
# Change some control characters to be bash-compatible.
bindkey ^U backward-kill-line  # Default kill-whole-line.

### Pull in aliases from shell-neutral files.
. "${HOME}/.shell_aliases"
if [[ -f "${HOME}/.zsh_aliases" ]]; then
  . "${HOME}/.zsh_aliases"
fi

### Set environment variables.
if [[ "${USER}" != "johntobin" ]]; then
  # Highlight other users in my prompt as a warning.
  _prompt_user="%F{red}%n%f"
else
  _prompt_user="%n"
fi
_prompt_nl=$'\n%{\r%}'
PS1="${_prompt_nl}I'm ${_prompt_user} on %m's %l @ %T, %D{%a %Y-%m-%d}, in %8~/"
PS1="${PS1}${_prompt_nl}What is thy bidding? "
export PS1

### Misc config.
# Do not add fg to history.  zsh doesn't have a way to completely remove it from
# history, it will be there immediately afterwards but will disappear after
# running any other command.
function zshaddhistory() {
  case "$1" in
    # The parameter appears to be exactly what was typed, including the newline.
    $'fg\n')
      return 1
      ;;
  esac
  return 0
}

# Experimenting with atuin.sh for history search.
if type atuin >& /dev/null; then
  eval "$(atuin init --disable-up-arrow zsh)"
fi

# Set tmux window title.
typeset -g -a tmux_title_stack
# This prevents the first item pushed from being overwritten by the directory.
tmux_title_stack[1]="placeholder for directory"

# Hook for overriding the directory to display.
_get_directory_for_tmux_window_title() {
  echo "${PWD:t}"
}

tmux_title_set_directory_portion() {
  tmux_title_stack[1]="$1"
}

# Perform the update, using the current directory as the first component.
tmux_title_update() {
  if [[ -z "$TMUX" ]]; then
    return 0
  fi
  # shellcheck disable=SC2296
  local full_title="${(j: | :)tmux_title_stack}"
  tmux rename-window -t "${TMUX_PANE}" "${full_title}"
}

tmux_title_hook() {
  tmux_title_set_directory_portion "$(_get_directory_for_tmux_window_title)"
  tmux_title_update
}

# Push a new segment onto the stack.
tmux_title_push() {
  tmux_title_stack+=("$*")
  tmux_title_update
}

# Pop the last segment off the stack.
tmux_title_pop() {
  if (( "${#tmux_title_stack}" == 0 )); then
    return 0
  fi
  tmux_title_stack[-1]=()
  tmux_title_update
}

# Clean up any lingering stack entries or directory overrides if a command was aborted.
tmux_title_precmd() {
  local expected_size=1
  if [[ "${USER}" != "johntobin" ]]; then
    expected_size=2
  fi

  local current_dir
  current_dir="$(_get_directory_for_tmux_window_title)"
  if (( ${#tmux_title_stack} > expected_size )) || [[ "${tmux_title_stack[1]}" != "${current_dir}" ]]; then
    if (( ${#tmux_title_stack} > expected_size )); then
      # shellcheck disable=SC2296
      tmux_title_stack=("${(@)tmux_title_stack[1,expected_size]}")
    fi
    tmux_title_hook
  fi
}

if [[ "${USER}" != "johntobin" ]]; then
  tmux_title_push "${USER}"
fi

autoload -Uz add-zsh-hook
add-zsh-hook chpwd tmux_title_hook
add-zsh-hook precmd tmux_title_precmd
tmux_title_hook
# Clear the pane_title tmux sets by default, the hostname isn't useful.
# Some tools will set pane_title.
printf "\033]2;\003"

### Local stuff
local_zsh_rc="${HOME}/.zshrc-local"
if [[ -f "${local_zsh_rc}" ]]; then
  . "${local_zsh_rc}"
fi
