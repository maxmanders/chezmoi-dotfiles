#!/usr/local/bin/zsh

alias assume=". assume"
alias awswhoami="aws sts get-caller-identity" 
alias be="bundle exec"
alias cd="z"
alias cz="chezmoi"
alias cat="bat --theme Nord "
# /usr/bin's ctags and diff are already universal-ctags and GNU diff on Linux
alias ctags="${HOMEBREW_PREFIX:-/usr}/bin/ctags"
alias crontab="VIM_CRONTAB=true crontab"
alias diff="${HOMEBREW_PREFIX:-/usr}/bin/diff"
alias f="flux"
alias find="fd"
alias fw="flux events --watch"
alias ghread="gh api notifications -X PUT -f read=true"
alias gist="gist -c"
alias glow="glow -nlp -w0"
alias grep="pcregrep --color=auto"
alias gup="gfo && ggpull"
alias h="history"
alias kittyreload="kill -SIGUSR1 $KITTY_PID"

# kubecolor colorizes kubectl output, but zsh's `kubectl completion zsh`
# invokes `kubectl __complete ...` internally — an alias here makes that
# call resolve to kubecolor, which colorizes the completion-protocol
# directive line (e.g. ":4") and breaks tab completion (raw escape codes
# show up instead of results). Route completion-protocol calls to the
# real binary; everything else still goes through kubecolor.
kubectl() {
  case "$1" in
    __complete|completion) command kubectl "$@" ;;
    *) kubecolor "$@" ;;
  esac
}
compdef _kubectl kubectl

alias ls="lsd"
alias l="ll"
alias less="less -m -g -i -J --underline-special --SILENT"
alias mkdir="mkdir -p"
alias more="less"
alias s="switch"
alias time-eastern="TZ=America/New_York date"
alias time-pacific="TZ=Canada/Pacific date"
alias time-uk="TZ=Europe/London date"
alias vi="nvim"
alias tfaa="terraform apply --auto-approve"
alias tg="terragrunt"
alias tga="terragrunt apply"
alias tgaa="terragrunt apply --auto-approve"
alias tgp="terragrunt plan"
alias v="nvim"
alias vim="nvim"
alias vimdiff="nvim -d"
alias wt="git-wt"
# wt is an alias, so it doesn't inherit git-wt's completion automatically —
# bind it explicitly (kept in sync with whatever git-wt's completion does).
compdef wt=git-wt
