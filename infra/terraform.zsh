export TF_PLUGIN_CACHE_DIR="$HOME/.terraform.d/plugin-cache"
mkdir -p "$HOME/.terraform.d/plugin-cache"

function tfaa(){
    terraform apply -auto-approve $*
}

function tfout(){
    terraform output $*
}

function tfshow(){
    terraform show $*
}

# for share images project
function remake(){
    _help "$1" \
        'usage: remake' 'terraform destroy then apply, both with -auto-approve.' && return
    tfd -auto-approve && tfa -auto-approve
}
