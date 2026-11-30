# Discover the shortcuts for the AI coding CLIs: claude, codex, cursor, agy.
#
#   aih                 # list every helper, grouped by tool
#   aih claude cx       # list only the named tools (prefix or short name)
#   aip                 # pick a tool, then fuzzy-pick one of its helpers
#   aip claude          # skip straight to the claude helpers
#
# In the helper picker, Esc goes back to the tool list (when you came from it)
# and Enter puts the helper on the prompt, ready for arguments.
#
# Helpers are parsed from the source files at call time, so new functions and
# aliases show up without editing this file. The description is the first line
# of the comment block directly above the definition, or the body itself when
# there is no comment. Names starting with `_` are treated as private and
# skipped.

# Path of this file, so fzf previews (separate processes) can source it.
typeset -g _aih_self="${${(%):-%x}:A}"

# Tools in display order; each maps to ~/Config/genai/<file>.zsh.
typeset -ga _aih_tools=(claude codex cursor agy)
typeset -gA _aih_file=(agy antigravity)

# Resolve a user-typed tool (exact, short name, or unique prefix).
_aih_tool() {
  local q="${1:l}" t
  case "$q" in
    c|cc) print claude; return ;;
    cx|o) print codex; return ;;
    ag|y|antigravity) print agy; return ;;
    cra|cur) print cursor; return ;;
  esac
  local -a hits=()
  for t in $_aih_tools; do [[ "$t" == "$q"* ]] && hits+=("$t"); done
  if (( ${#hits} == 1 )); then
    print "$hits[1]"
  else
    print -u2 "aih: unknown tool '$1' (tools: ${(j:, :)_aih_tools})"
    return 1
  fi
}

# Emit one TSV row per helper: tool, name, desc, file, start, end.
# start/end span the preceding comment block through the closing brace.
# Optional args: tool names to limit the scan to.
_aih_scan() {
  local t f
  for t in "${@:-$_aih_tools[@]}"; do
    f="$HOME/Config/genai/${_aih_file[$t]:-$t}.zsh"
    [[ -r "$f" ]] || continue
    awk -v file="$f" -v tool="$t" '
      function flush_comment() { cstart = 0; cfirst = "" }
      function emit(name, desc, s) {
        if (name ~ /^_/) return
        if (desc == "") desc = body
        gsub(/\t/, " ", desc)
        pending_name = name; pending_desc = desc; pending_start = s
      }
      function done(e) {
        if (pending_name != "")
          printf "%s\t%s\t%s\t%s\t%d\t%d\n", tool, pending_name, \
            pending_desc, file, pending_start, e
        pending_name = ""
      }
      {
        line = $0
        if (infunc) {
          if (line ~ /^}/) { infunc = 0; done(NR); next }
          # No comment above: describe by the first body line.
          if (pending_desc == "" && line !~ /^[ ]*(#|$)/) {
            pending_desc = line; sub(/^[ ]+/, "", pending_desc)
            gsub(/\t/, " ", pending_desc)
          }
          next
        }
        # unalias guards sit between a comment and its function.
        if (line ~ /^unalias /) next
        if (line ~ /^#/) {
          if (!cstart) {
            cstart = NR
            c = line; sub(/^#+[ ]*/, "", c); cfirst = c
          }
          next
        }
        if (line ~ /^alias [A-Za-z0-9_.-]+=/) {
          name = line; sub(/^alias /, "", name); sub(/=.*/, "", name)
          body = line; sub(/^alias [^=]+=/, "", body)
          emit(name, cfirst, cstart ? cstart : NR); done(NR)
          flush_comment(); next
        }
        if (line ~ /^[A-Za-z0-9_.-]+[ ]*\(\)[ ]*\{/) {
          name = line; sub(/[ ]*\(\).*/, "", name)
          body = line; sub(/^[^{]*\{[ ]*/, "", body)
          sub(/[ ]*}[ ]*$/, "", body); sub(/[ ;]*$/, "", body)
          emit(name, cfirst, cstart ? cstart : NR)
          if (line ~ /}[ ]*$/) done(NR)
          else infunc = 1
          flush_comment(); next
        }
        flush_comment()
      }
    ' "$f"
  done
}

# List every helper, grouped by tool.
aih() {
  _help "$1" \
    'usage: aih [tool...]' 'List AI CLI helpers, grouped by tool.' && return
  local -a tools=() t
  for t in "$@"; do tools+=("$(_aih_tool "$t")") || return 1; done
  _aih_scan "${tools[@]}" | awk -F'\t' '
    {
      if ($1 != last) {
        if (NR > 1) print ""
        printf "\033[1;36m%s\033[0m\n", $1
        last = $1
      }
      d = $3
      if (length(d) > 70) d = substr(d, 1, 67) "..."
      printf "  \033[33m%-12s\033[0m %s\n", $2, d
    }
  '
}

_aip_fzf() {
  fzf --ansi \
    --height=60% \
    --layout=reverse \
    --border=rounded \
    --preview-window=right:55%:wrap \
    "$@"
}

# Step 1: pick a tool. Prints the tool name.
_aip_pick_tool() {
  local t n
  for t in $_aih_tools; do
    n=$(_aih_scan "$t" | wc -l | tr -d ' ')
    printf '%-12s %s helpers\n' "$t" "$n"
  done | _aip_fzf \
      --prompt="tool> " \
      --header="Enter: browse helpers   Esc: quit" \
      --preview="zsh -c 'source ${(q)_aih_self:h:h}/help.zsh
        source ${(q)_aih_self}; aih {1}'" \
    | awk '{print $1}'
}

# Step 2: pick a helper of one tool. Prints the helper name.
_aip_pick_helper() {
  local tool="$1" back="$2"
  local hint="Enter: put on prompt"
  [[ -n "$back" ]] && hint+="   Esc: back to tools"
  _aih_scan "$tool" | awk -F'\t' '{
      printf "%-12s\t%s\t%s\t%s\t%s\n", $2, $3, $4, $5, $6
    }' | _aip_fzf \
      --delimiter='\t' \
      --with-nth='1,2' \
      --prompt="$tool> " \
      --header="$hint" \
      --preview='sed -n {4},{5}p {3}' \
    | awk -F'\t' '{gsub(/ /, "", $1); print $1}'
}

# Pick a tool, then fuzzy-pick one of its helpers.
aip() {
  _help "$1" \
    'usage: aip [tool]' 'Fuzzy-pick an AI CLI helper and put it on the prompt.' && return
  local tool name
  if (( $# )); then
    tool=$(_aih_tool "$1") || return 1
    name=$(_aip_pick_helper "$tool")
  else
    while true; do
      tool=$(_aip_pick_tool)
      [[ -z "$tool" ]] && return
      name=$(_aip_pick_helper "$tool" back)
      [[ -n "$name" ]] && break
    done
  fi
  [[ -n "$name" ]] && print -z -- "$name "
}
