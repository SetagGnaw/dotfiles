# prometheus
promstart(){
    _help "$1" \
        'usage: promstart' 'Run prometheus with ./prometheus.yml.' && return
    pwd
    prometheus --config.file=./prometheus.yml 
}
promrestart(){
    _help "$1" \
        'usage: promrestart' 'Send prometheus SIGHUP to reload its config.' && return
    # curl -X POST http://localhost:9090/-/reload
    kill -HUP $(pgrep prometheus)
}
promkill(){
    _help "$1" 'usage: promkill' 'Kill prometheus.' && return
    pkill prometheus
}
promstatus(){
    pgrep prometheus
}


# alertmanager
alertstart(){
    _help "$1" \
        'usage: alertstart' 'Run alertmanager with ./alertmanager.yml.' && return
    alertmanager --config.file=./alertmanager.yml 
}
alertrestart(){
    _help "$1" \
        'usage: alertrestart' 'Kill alertmanager and run it again.' && return
    pkill alertmanager && alertmanager --config.file=./alertmanager.yml 
}
alertstatus(){
    pgrep alertmanager
}
# promtool check rules prometheus.rules.yml;
# promtool check config prometheus.yml


# node exporter
nodestart_helper(){
    local dir=/Users/gateswang/Programming/Learning/prometheus/node_exporter
    if [[ ! -x "$dir/node_exporter" ]]; then
        print -u2 "nodestart: $dir/node_exporter not found"
        return 1
    fi
    # Subshell: do not leak the cd into the interactive shell.
    (
        cd "$dir" || exit 1
        ./node_exporter --web.listen-address 127.0.0.1:8081 2>&1 &
        ./node_exporter --web.listen-address 127.0.0.1:8082 2>&1 &
        ./node_exporter --web.listen-address 127.0.0.1:9100 2>&1 &
    )
}
nodestart(){
    _help "$1" \
        'usage: nodestart' 'Start node_exporter on ports 8081, 8082, and 9100.' && return
    nodestart_helper 2>&1 &
}
nodekill(){
    _help "$1" 'usage: nodekill' 'Kill node_exporter.' && return
    pkill node_exporter
}
nodestatus(){
    pgrep node_exporter
}

