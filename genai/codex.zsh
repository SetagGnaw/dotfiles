# Codex CLI helpers.

# Start codex in full-auto mode
o() { codex --ask-for-approval never --sandbox danger-full-access "$@"; }
ocfg() {
  code ~/Config/.vscode/codex.code-workspace
}

# Preview archiving Codex sessions outside $PWD; pass --apply to archive globally.
oclean() { command "$HOME/Config/.scripts/codex-clean-sessions" "$@"; }
