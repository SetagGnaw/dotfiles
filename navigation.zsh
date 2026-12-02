cdpath=(. ..)

_find_upward() {
  local target=$1 dir=$PWD
  while [[ $dir != "/" ]]; do
    if [[ -e "$dir/$target" ]]; then
      echo "$dir"
      return
    fi
    dir=${dir:h}
  done
  return 1
}

function mkcd (){
	_help "$1" 'usage: mkcd <dir>' 'Create a directory and cd into it.' && return
	mkdir $1
	cd $1
}

function mkcd.. (){
	_help "$1" \
		'usage: mkcd.. <dir>' 'Create a sibling directory and cd into it.' && return
	mkdir ../$1
	cd ../$1
}

# Configured targets; existence is checked on every use, so restored folders reappear.
typeset -ga _qcd_targets=(
  'repos:~/Programming/repos'
  'learning:~/Programming/repos/learning'
  'learning2:~/Programming/repos/learning2'
  'k8s:~/Programming/repos/learning/02-tools/infra/k8s'
  'argo:~/Programming/repos/learning/02-tools/infra/argo'
  'config:~/Config'
  'projects:~/Programming/repos/projects'
  'go:~/Programming/repos/projects/go'
  'claude:~/.claude'
  'resume:~/Documents/job/resume'
  'jobs:~/Programming/repos/projects/jobs-project'
  'vsext:~/Programming/vscode-extensions'
  'mcp:~/Programming/repos/mcp/'
  'leetcode:~/Programming/repos/leetcode'
  'ai:~/.ai-shared'
)

# Resolve a configured key: 1 means unknown, 2 means the folder is unavailable.
_qcd_resolve() {
  local entry dir
  for entry in "${_qcd_targets[@]}"; do
    [[ ${entry%%:*} == "$1" ]] || continue
    dir=${entry#*:}
    [[ $dir == '~/'* ]] && dir="$HOME/${dir#\~/}"
    [[ -d $dir ]] || return 2
    print -r -- "$dir"
    return 0
  done
  return 1
}

# Emit only targets whose folders currently exist, including valid directory symlinks.
_qcd_valid_targets() {
  local entry
  for entry in "${_qcd_targets[@]}"; do
    _qcd_resolve "${entry%%:*}" >/dev/null && print -r -- "$entry"
  done
  return 0
}

# Show the current list, rather than keeping a separate static copy.
_qcd_help() {
  print -r -- 'usage: qcd <key> | qcdc [key or fuzzy query]'
  print -r -- 'qcdc: pick a target with fzf; exact keys open directly in a new VS Code window.'
  print -rl -- '' 'keys (existing folders only):'
  local entry
  while IFS= read -r entry; do
    printf '  %-9s %s\n' "${entry%%:*}" "${entry#*:}"
  done < <(_qcd_valid_targets)
}

# quick cd
function qcd(){
	if [[ -z $1 || $1 == (help|-h|--help) ]]; then
		_qcd_help
		return 0
	fi
	local dir
	dir=$(_qcd_resolve "$1") || {
		echo "qcd: unknown key or unavailable folder '$1'"
		echo "run 'qcd' to see available keys"
		return 1
	}
	cd "$dir" || return
	pwd
	ls
}

# Pick a target by fuzzy key or path; cancellation leaves VS Code untouched.
_qcd_pick() {
  if ! command -v fzf >/dev/null 2>&1; then
    print -u2 -- "qcdc: fzf is required for the picker; use an exact key or install fzf."
    return 1
  fi
  local entry selected
  selected=$(
    _qcd_valid_targets | while IFS= read -r entry; do
      printf '%s\t%s\n' "${entry%%:*}" "${entry#*:}"
    done | command fzf --no-exact --no-multi --height=40% --layout=reverse \
      --border --delimiter=$'\t' --prompt='qcdc> ' \
      --header='Enter: open in VS Code   Esc: cancel' --query="$*"
  ) || return
  [[ -n $selected ]] || return 1
  _qcd_resolve "${selected%%$'\t'*}"
}

# Open an exact target directly, or fuzzy-pick a target in a new VS Code window.
function qcdc(){
  _help "$1" 'usage: qcdc [key or fuzzy query]' \
    'Open an exact key directly; otherwise fuzzy-pick a target with fzf.' && return
  if [[ $1 == help ]]; then
    _qcd_help
    return 0
  fi
  local dir result
  dir=$(_qcd_resolve "$*")
  result=$?
  if (( result == 2 )); then
    print -u2 -- "qcdc: folder for '$*' no longer exists."
    return 1
  elif (( result != 0 )); then
    dir=$(_qcd_pick "$@") || return
  fi
  [[ -d $dir ]] || { print -u2 -- "qcdc: folder no longer exists: $dir"; return 1; }
  code -n "$dir"
}

_qcd(){
  local -a targets
  targets=("${(@f)$(_qcd_valid_targets)}")
  _describe 'qcd target' targets
}
compdef _qcd qcd qcdc 2>/dev/null

# Override oh-my-zsh's `d`: bare number jumps to that dir-stack slot.
#   d         -> show top 10 entries of the dir stack
#   d 2       -> jump to stack slot 2 as numbered by `dirs -v`
#   d -v ...  -> pass flags through to `dirs`
# Uses `cd -N` because oh-my-zsh sets PUSHD_MINUS, which swaps the meaning of
# `+` and `-`; `-N` is what actually matches the indices in `dirs -v`.
d() {
  if [[ -n $1 ]]; then
    if [[ $1 =~ ^[0-9]+$ ]]; then
      cd "-$1"
    else
      dirs "$@"
    fi
  else
    dirs -v | head -n 10
  fi
}
compdef _dirs d 2>/dev/null
