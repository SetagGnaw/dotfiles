# Multipass VM helpers for managing local Linux / Ubuntu instances.
# Requires Canonical Multipass (install via: brew install --cask multipass)

_mp_zsh=${(%):-%x}

source "${_mp_zsh:A:h}/multipass-helper.zsh"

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

# Interactive VM menu with no args (pick a VM, then an action), else multipass.
mp() {
  if (( $# )); then
    command multipass "$@"
    return
  fi
  _mp_require || return
  local rows row vm state out key act
  while true; do
    rows=$(_mp_vm_rows) || return 1
    row=$(print -r -- "$rows" | _mp_pick_vm) || return 0
    vm=${row%%$'\t'*}
    state=${${row#*$'\t'}%%$'\t'*}
    case "$vm" in
      @new) _mp_launch; continue ;;
      @purge) _mp_do purge; continue ;;
    esac
    out=$(_mp_pick_action "$vm" "$state") || continue
    key=${out%%$'\n'*}
    act=${${out#*$'\n'}%%$'\t'*}
    if [[ "$key" == ctrl-e ]]; then
      print -z -- "$(_mp_cmd "$act" "$vm")"
      return
    fi
    _mp_do "$act" "$vm"
    (( ${_mp_exits[(Ie)$act]} )) && return
  done
}

# What each menu action does, shown beside it in the action list.
typeset -gA _mp_desc=(
  shell   "open an interactive shell"
  exec    "run one command"
  push    "copy a host file or dir into the VM"
  pull    "copy a file or dir out of the VM"
  mount   "mount a host dir into the VM"
  umount  "remove a mount"
  ip      "show IPs, copy the first one"
  start   "boot or resume the VM"
  stop    "shut the VM down"
  restart "reboot the VM"
  suspend "pause the VM, keeping its memory"
  delete  "delete (recoverable until purged)"
  destroy "delete and purge (permanent)"
  recover "undo a delete"
  purge   "purge every deleted VM (permanent)"
)

# Actions that end the menu; the rest change state and return to the VM list.
typeset -ga _mp_exits=(shell exec push pull ip)

# Step 1: pick a VM (or a menu entry) from rows on stdin.
_mp_pick_vm() {
  local self=${(q)_mp_helper}
  _mp_fzf \
    --with-nth=3 \
    --prompt="vm> " \
    --header="Enter: actions   Ctrl-R: refresh   Esc: quit" \
    --preview="source $self; _mp_preview {1}" \
    --preview-window=right:50%:wrap \
    --bind="ctrl-r:reload(source $self; _mp_vm_rows)"
}

# Actions that make sense for a VM in a given state, one row each.
# Never calls `multipass info` (0.2s to 5s+), so the list appears at once;
# umount checks for mounts only when picked.
_mp_actions() {
  local vm="$1" state="$2" k
  local -a keys
  case "$state" in
    Running)
      keys=(shell exec push pull mount umount ip
        stop restart suspend delete destroy) ;;
    Stopped) keys=(start shell delete destroy) ;;
    Suspended) keys=(start shell stop delete destroy) ;;
    Deleted) keys=(recover purge) ;;
    *) keys=(start stop restart shell delete) ;;
  esac
  for k in $keys; do
    printf '%s\t%-8s %-36s \e[2m%s\e[0m\n' \
      "$k" "$k" "$_mp_desc[$k]" "$(_mp_cmd "$k" "$vm")"
  done
}

# Step 2: pick an action for one VM. Prints the pressed key, then the row.
_mp_pick_action() {
  _mp_actions "$1" "$2" | _mp_fzf \
    --with-nth=2 \
    --prompt="$1 ($2)> " \
    --header="Enter: run   Ctrl-E: put command on prompt   Esc: back" \
    --expect=ctrl-e
}

# The multipass command behind an action, for display and Ctrl-E.
_mp_cmd() {
  local vm="$2" dir="${PWD:t}"
  case "$1" in
    exec) print -r -- "multipass exec $vm -- " ;;
    push) print -r -- "multipass transfer -r -p <path> $vm:/home/ubuntu/" ;;
    pull) print -r -- "multipass transfer -r -p $vm:<path> ." ;;
    mount)
      print -r -- \
        "multipass mount ${(q-)PWD} $vm:/home/ubuntu/${(q-)dir}" ;;
    umount) print -r -- "multipass umount $vm:<path>" ;;
    ip) print -r -- "multipass info $vm | grep -A1 IPv4" ;;
    destroy) print -r -- "multipass delete --purge $vm" ;;
    purge) print -r -- "multipass purge" ;;
    *) print -r -- "multipass $1 $vm" ;;
  esac
}

# Step 3: run an action, asking for any values it needs.
_mp_do() {
  local act="$1" vm="$2" a b
  case "$act" in
    shell|start|stop|restart|suspend|recover)
      _mp_run multipass "$act" "$vm" ;;
    delete)
      _mp_confirm "Delete $vm? (recover undoes it until a purge)" &&
        _mp_run multipass delete "$vm" ;;
    destroy)
      _mp_confirm "Permanently delete $vm?" &&
        _mp_run multipass delete --purge "$vm" ;;
    purge)
      _mp_confirm "Permanently remove every deleted VM?" &&
        _mp_run multipass purge ;;
    exec)
      _mp_ask a "Command to run in $vm" || return
      [[ -n "$a" ]] && _mp_run multipass exec "$vm" -- bash -lc "$a" ;;
    push)
      _mp_ask a "Host path" "$PWD/" || return
      _mp_ask b "Copy to (in $vm)" "/home/ubuntu/" || return
      _mp_run multipass transfer -r -p "${a/#\~/$HOME}" "$vm:$b" ;;
    pull)
      _mp_ask a "Path in $vm" "/home/ubuntu/" || return
      _mp_ask b "Save to (host)" "$PWD/" || return
      _mp_run multipass transfer -r -p "$vm:$a" "${b/#\~/$HOME}" ;;
    mount)
      _mp_ask a "Host dir" "$PWD" || return
      a=${${a/#\~/$HOME}%/}
      _mp_ask b "Mount at (in $vm)" "/home/ubuntu/${a:t}" || return
      _mp_run multipass mount "$a" "$vm:$b" ;;
    umount)
      a=$(_mp_mounts "$vm")
      if [[ -z "$a" ]]; then
        print -P "%F{8}$vm has no mounts%f"
        return
      fi
      a=$(print -r -- "$a" | _mp_fzf --select-1 --with-nth=1,2 \
        --prompt="unmount> " --header="Esc: back") || return
      _mp_run multipass umount "$vm:${a%%$'\t'*}" ;;
    ip)
      a=$(command multipass info "$vm" --format json |
        command jq -r --arg vm "$vm" '.info[$vm].ipv4[]')
      print -r -- "$a"
      print -rn -- "${a%%$'\n'*}" | pbcopy &&
        print -P "%F{8}copied ${a%%$'\n'*}%f" ;;
  esac
}

# Launch flow: pick an image, then fill in pre-filled name and sizes.
_mp_launch() {
  local image name cpus=2 mem=2G disk=20G init
  image=$(command multipass find --format json | command jq -r '
      .images | to_entries
      | sort_by([.value.os != "Ubuntu",
          (.value.release | test("LTS") | not),
          -((.key | tonumber?) // 0)])[]
      | [.key, (.key + "  "), "\(.value.os) \(.value.release)  ",
          (.value.aliases | join(", "))] | @tsv' |
    _mp_fzf --with-nth=2.. --prompt="image> " \
      --header="Pick an image   Esc: back") || return
  image=${image%%$'\t'*}
  _mp_ask name "Name (empty = random)" || return
  _mp_ask cpus "CPUs" "$cpus" || return
  _mp_ask mem "Memory" "$mem" || return
  _mp_ask disk "Disk" "$disk" || return
  _mp_ask init "cloud-init file (optional)" || return
  local -a cmd=(multipass launch "$image" -c "$cpus" -m "$mem" -d "$disk")
  [[ -n "$name" ]] && cmd+=(-n "$name")
  [[ -n "$init" ]] && cmd+=(--cloud-init "${init/#\~/$HOME}")
  _mp_run "${cmd[@]}"
}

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
  _help "$1" \
    'usage: mpip [vm]' 'Print a VM'\''s IPv4 address, or list all VM IPs.' && return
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
