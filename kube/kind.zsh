kindcr() {
  _help "$1" 'usage: kindcr' 'Create a kind cluster.' && return
  kind create cluster
}

kindre() {
  _help "$1" \
    'usage: kindre' 'Delete the kind cluster and create a new one.' && return
  kind delete cluster && kind create cluster
}
