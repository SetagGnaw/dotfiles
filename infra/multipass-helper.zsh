# Small utilities shared by infra/multipass.zsh and its `mp` menu.
#
# Self-contained (functions only) so fzf preview and reload subprocesses can
# source this file alone with `zsh --no-rcs -c`.

typeset -g _mp_helper="${${(%):-%x}:A}"

# Fail early when multipass, fzf, or jq is missing.
_mp_require() {
  local cmd
  for cmd in multipass fzf jq; do
    if ! (( $+commands[$cmd] )); then
      print -u2 "mp: '$cmd' is not installed"
      return 1
    fi
  done
}

# fzf with the menu's shared look.
_mp_fzf() {
  command fzf --ansi \
    --height=60% \
    --layout=reverse \
    --border=rounded \
    --pointer="▶" \
    --delimiter='\t' \
    --with-shell="zsh --no-rcs -c" \
    "$@"
}

# Print a command dimmed, then run it.
_mp_run() {
  print -P "%F{8}\$ ${(j: :)${(q-)@}}%f"
  command "$@"
}

# Ask for a value on the prompt line, pre-filled with an editable default.
# Usage: _mp_ask <var> <prompt> [default]
_mp_ask() {
  local _mp_val="${3-}"
  vared -p "%B$2%b: " _mp_val || return 1
  : ${(P)1::=$_mp_val}
}

# Yes/no question that defaults to No.
_mp_confirm() {
  local ok=1
  read -q "?$1 [y/N] " && ok=0
  print
  return $ok
}

# Color a VM state name.
_mp_state_color() {
  case "$1" in
    Running) print -n $'\e[32m' ;;
    Stopped) print -n $'\e[33m' ;;
    Suspended) print -n $'\e[34m' ;;
    Deleted) print -n $'\e[31m' ;;
    *) print -n $'\e[35m' ;;
  esac
}

# Rows for the VM list: name, state, then the colored display line.
# Menu entries (launch, purge) use names starting with '@'.
_mp_vm_rows() {
  local json name state ip release has_deleted=0
  json=$(command multipass list --format json 2>/dev/null) || {
    print -u2 "mp: multipass daemon is not reachable"
    return 1
  }
  while IFS=$'\t' read -r name state ip release; do
    [[ "$state" == Deleted ]] && has_deleted=1
    printf '%s\t%s\t%-20s %s%-10s\e[0m %-16s \e[2m%s\e[0m\n' \
      "$name" "$state" "$name" "$(_mp_state_color "$state")" "$state" \
      "$ip" "$release"
  done < <(print -r -- "$json" | command jq -r '.list[]
    | [.name, .state, (.ipv4[0] // "--"), .release] | @tsv')
  printf '@new\t\t\e[36m+ launch a new VM\e[0m\n'
  (( has_deleted )) &&
    printf '@purge\t\t\e[31m- purge deleted VMs (permanent)\e[0m\n'
  return 0
}

# Preview pane for the VM list.
_mp_preview() {
  case "$1" in
    @new)
      print "Launch a new VM.\n"
      print "You pick an image, then a name, CPUs, memory, disk, and an"
      print "optional cloud-init file. Every value is pre-filled."
      ;;
    @purge)
      print "Permanently remove every deleted VM:\n"
      command multipass list --format json |
        command jq -r '.list[] | select(.state == "Deleted") | "  " + .name'
      ;;
    *) command multipass info "$1" ;;
  esac
}

# Mount points inside a VM, one "target<TAB>source" per line.
_mp_mounts() {
  command multipass info "$1" --format json 2>/dev/null |
    command jq -r --arg vm "$1" '.info[$vm].mounts // {}
      | to_entries[] | [.key, .value.source_path] | @tsv'
}

# Fuzzy pick a VM name from `multipass list` (used by mps, mpstart, ...).
_mp_pick() {
  local header="${1:-Select VM}"
  if ! (( $+commands[multipass] )); then
    echo "multipass is not installed" >&2
    return 1
  fi
  if ! (( $+commands[fzf] )); then
    echo "fzf is required for interactive selection" >&2
    return 1
  fi
  local output
  output=$(command multipass list 2>/dev/null)
  if [[ -z "$output" ]]; then
    echo "No multipass VMs found or daemon not reachable" >&2
    return 1
  fi
  local line
  line=$(echo "$output" | fzf --header-lines=1 --reverse --height=40% \
    --border=rounded --prompt="  " --pointer="▶" --header="$header") ||
    return 130
  local name
  name=$(echo "$line" | awk '{print $1}')
  [[ -n "$name" ]] && echo "$name"
}
