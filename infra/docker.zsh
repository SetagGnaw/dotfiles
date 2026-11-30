function dstop() {
  _help "$1" 'usage: dstop' 'Force-kill Docker.' && return
  pkill -9 Docker
  pkill -9 com.docker
}

function dstart() {
  _help "$1" 'usage: dstart' 'Open Docker.' && return
  open -a Docker
}
