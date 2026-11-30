# Shared -h/--help check for the helpers in this repo. Source before them.

# _help <first-arg> <line>...
# If <first-arg> is -h or --help, print the lines and succeed. Usage:
#   _help "$1" 'usage: foo <bar>' 'What foo does.' && return
_help() {
  [[ $1 == (-h|--help) ]] || return 1
  shift
  print -rl -- "$@"
}
