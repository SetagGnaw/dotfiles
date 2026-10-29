# Multipass VM helpers for managing local Linux / Ubuntu instances.
# Requires Canonical Multipass (install via: brew install --cask multipass)

_mp_zsh=${(%):-%x}

# Fuzzy pick a VM name from `multipass list`.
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
  line=$(echo "$output" | fzf --header-lines=1 --reverse --height=40% --border=rounded --prompt="  " --pointer="▶" --header="$header") || return 130
  local name
  name=$(echo "$line" | awk '{print $1}')
  [[ -n "$name" ]] && echo "$name"
}

# List all mp* helper commands with descriptions.
mphelp() {
  awk '
    /^# / { buf = (buf ? buf " " : "") substr($0, 3); next }
    /^mp[a-zA-Z_]*\(\)/ {
      name = $1; sub(/\(\).*/, "", name)
      if (buf) printf "  %-12s %s\n", name, buf
      buf = ""; next
    }
    !/^#/ { buf = "" }
  ' "$_mp_zsh"
}

# Run multipass CLI with pass-through arguments.
mp() { command multipass "$@"; }

# List all instances and their current status.
mpl() { command multipass list "$@"; }

# Search for available images and blueprints.
mpfind() { command multipass find "$@"; }

# Launch a new VM instance (e.g., mpnew 24.04 -n dev -c 2 -m 4G -d 20G).
mpnew() { command multipass launch "$@"; }

# Open an interactive shell inside a VM.
mps() {
  if (( $# > 0 )); then
    command multipass shell "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "Shell into VM") || return
    [[ -n "$vm" ]] && command multipass shell "$vm"
  else
    command multipass shell
  fi
}

# Execute a command inside a VM (e.g., mpx dev -- uname -a).
mpx() { command multipass exec "$@"; }

# Start an instance (picks interactively if no VM specified).
mpstart() {
  if (( $# > 0 )); then
    command multipass start "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "Start VM") || return
    [[ -n "$vm" ]] && command multipass start "$vm"
  else
    command multipass start
  fi
}

# Stop an instance (picks interactively if no VM specified).
mpstop() {
  if (( $# > 0 )); then
    command multipass stop "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "Stop VM") || return
    [[ -n "$vm" ]] && command multipass stop "$vm"
  else
    command multipass stop
  fi
}

# Restart an instance (picks interactively if no VM specified).
mprestart() {
  if (( $# > 0 )); then
    command multipass restart "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "Restart VM") || return
    [[ -n "$vm" ]] && command multipass restart "$vm"
  else
    command multipass restart
  fi
}

# Delete an instance (picks interactively if no VM specified).
mpdel() {
  if (( $# > 0 )); then
    command multipass delete "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "Delete VM") || return
    [[ -n "$vm" ]] && command multipass delete "$vm"
  else
    echo "Usage: mpdel <vm-name> (or select interactively)" >&2
    return 1
  fi
}

# Purge all deleted instances permanently.
mppurge() { command multipass purge "$@"; }

# Show detailed information about an instance (or --all if none specified).
mpinfo() {
  if (( $# > 0 )); then
    command multipass info "$@"
  elif (( $+commands[fzf] )); then
    local vm
    vm=$(_mp_pick "VM Info") || return
    [[ -n "$vm" ]] && command multipass info "$vm"
  else
    command multipass info --all
  fi
}

# Print the IPv4 address of a VM, or list all running VM IPs.
mpip() {
  if (( $# > 0 )); then
    command multipass info "$1" 2>/dev/null | awk '/IPv4:/ {print $2}'
  else
    command multipass list 2>/dev/null | awk 'NR>1 && $3 !~ /^--/ && NF >= 3 {printf "%-20s %s\n", $1, $3}'
  fi
}

# Mount a host path into an instance (e.g., mpmount ~/project dev:/home/ubuntu/project).
mpmount() { command multipass mount "$@"; }

# Unmount a path from an instance.
mpumount() { command multipass umount "$@"; }

# Inherit multipass completions for mp if available
if (( $+functions[compdef] )); then
  compdef mp=multipass 2>/dev/null
fi
