CONFIGPATH="$HOME/Config"
ZSHPATH="$HOME/.zshrc"

# Short terminal/tab titles. Oh My Zsh's lib/termsupport.zsh defaults the window
# title to "%n@%m:%~" (user@host:full-path), which VS Code shows verbatim as the
# terminal tab name because terminal.integrated.tabs.title is "${sequence}".
# These assignments are unconditional in termsupport.zsh, so this file must stay
# sourced after "source $ZSH/oh-my-zsh.sh" in .zshrc for the override to stick.
# %1~ is the current directory's basename ("~" when at home).
ZSH_THEME_TERM_TITLE_IDLE="%1~"
ZSH_THEME_TERM_TAB_TITLE_IDLE="%1~"

# # Auto-reload zshrc when config files change
# RC_AUTO_RELOAD=true
# _rc_mtime() { stat -f %m "$CONFIGPATH"/**/.*.sh(DN) 2>/dev/null | sort -rn | head -1; }
# _RC_LAST_MTIME=$(_rc_mtime)
# _rc_auto_reload() {
#   [[ "$RC_AUTO_RELOAD" == true ]] || return
#   local cur=$(_rc_mtime)
#   if [[ "$cur" != "$_RC_LAST_MTIME" ]]; then
#     _RC_LAST_MTIME=$cur
#     unset _comp_setup
#     source "$ZSHPATH" && echo "sourced .zshrc (config changed)"
#   fi
# }
# autoload -Uz add-zsh-hook
# add-zsh-hook precmd _rc_auto_reload

function rc(){
  code -n "$CONFIGPATH"
}

function rz(){
  _help "$1" 'usage: rz' 'Re-source .zshrc.' && return
  unset _comp_setup
  source "$ZSHPATH" || return
  rehash
  if command -v opam >/dev/null 2>&1; then
    eval "$(opam env)"
  fi
  echo "sourced .zshrc at $ZSHPATH"
}

function rccache(){
  _help "$1" 'usage: rccache' 'Delete the zsh completion caches.' && return
  local cache="${ZSH_CACHE_DIR:-$HOME/.oh-my-zsh/cache}"
  rm -f "$cache/completions/_kubectl"
  rm -f ~/.zcompdump*
  echo "cleared zsh completion cache at $cache/completions/"
}

function brewsync(){
  _help "$1" \
    'usage: brewsync' 'Add installed tools while preserving Brewfile entries.' && return
  local dump_file
  dump_file=$(mktemp "${TMPDIR:-/tmp}/brewsync.XXXXXXXX") || return 1
  command brew bundle dump \
    --file "$dump_file" \
    --force \
    --no-describe \
    --formula \
    --cask \
    --tap \
    --mas \
    --vscode \
    --go \
    --cargo \
    --uv \
    --krew \
    --npm || {
      command rm -f -- "$dump_file"
      return 1
    }
  command python3 "$CONFIGPATH/.scripts/merge-brewfile.py" \
    "$CONFIGPATH/Brewfile" "$dump_file"
  local result=$?
  command rm -f -- "$dump_file"
  return "$result"
}

# Track successful Homebrew installs in the Brewfile for interactive shells.
function brew(){
  command brew "$@"
  local brew_status=$?
  if (( brew_status == 0 )) && \
    { [[ "$1" == install || "$1" == reinstall ]] ||
      [[ "$1" == bundle && ( $# -eq 1 || "$2" == install ) ]]; }; then
    brewsync || print -u2 'Homebrew succeeded, but Brewfile sync failed.'
  fi
  return "$brew_status"
}

_fn_tagged_lines(){
  local -A tags
  local -a groups=(
    "rc:       rc rz rccache fns als"
    "shell:    ppath cp2 wtf portkill brewsync"
    "nav:      mkcd mkcd.. qcd qcdc"
    "aws:      prof freetier"
    "github:   ghauth ghdelete ghinit ghcreate"
    "git:      gra gc gca gall gch gchb gcot gcoo gs gl gl1 glr gpl grst gr grt grth"
    "terraform:tfa tfaa tfd tfi tfout tfp"
    "k8s:      kdebug kdr kfcan kfcm kfcr kfd kfe kfg kfl kfla kfrm kfrun kfsec klarm kn knd kneat knp knsvc krew kva"
  )
  for entry in $groups; do
    local cat=${entry%%:*}
    for fn in ${=entry#*:}; do tags[$fn]=$cat; done
  done
  # `--` ends option parsing (some plugin functions start with `-`); the
  # filter also hides those `-`/`+` prefixed plugin internals.
  print -rl -- ${(ok)functions} | grep -v '^[_+-]' | while read fn; do
    echo "${fn}=${tags[$fn]:-function}"
  done
}

function fns(){
  (( $+commands[python3] )) || { echo "[error] No python executable detected"; return; }
  _fn_tagged_lines | python3 "/Users/gateswang/.oh-my-zsh/plugins/aliases/cheatsheet.py" "$@"
}

function als(){
  (( $+commands[python3] )) || { echo "[error] No python executable detected"; return; }
  { alias; _fn_tagged_lines; } | python3 "/Users/gateswang/.oh-my-zsh/plugins/aliases/cheatsheet.py" "$@";
}
