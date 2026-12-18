#!/usr/bin/env zsh

# ~/.local/bin holds uv (macOS) and mise (Linux, bootstrapped by chezmoi).
export PATH="/usr/local/bin:$HOME/.local/bin:$PATH"

# Prepended (not appended) so Homebrew's git (and its matching zsh completion
# script in HOMEBREW_PREFIX/share/zsh/site-functions) wins over /usr/bin's
# older Apple-patched git — a version mismatch there breaks `git <TAB>` with
# "unknown option `aliases-for-completion'".
if [[ -n "${HOMEBREW_PREFIX}" ]]; then
  export PATH="${HOMEBREW_PREFIX}/bin:${HOMEBREW_PREFIX}/sbin:${HOMEBREW_PREFIX}/opt/coreutils/libexec/gnubin:$PATH"
fi
export PATH="$HOME/bin:$PATH"
export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"
export PATH="$PATH:/bin"

export AWS_PAGER=

export EDITOR=nvim

export FZF_DEFAULT_COMMAND='ag --nocolor --ignore node_modules --ignore venv --ignore .venv -g ""'

export GIT_EDITOR=nvim

# Ubuntu's source-highlight package doesn't put the script on PATH
LESSPIPE="$(command -v src-hilite-lesspipe.sh || echo /usr/share/source-highlight/src-hilite-lesspipe.sh)"
if [[ -r "${LESSPIPE}" ]]; then
  export LESSOPEN="| ${LESSPIPE} %s"
fi
export LESS=' -R -X -F '
source ${HOMEBREW_PREFIX:-/usr}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
# Default comment style (fg=black,bold) is barely visible on dark themes
ZSH_HIGHLIGHT_STYLES[comment]='fg=245'

# GNU man pages are already the default on Linux
if [[ -n "${HOMEBREW_PREFIX}" ]]; then
  export MANPATH="${HOMEBREW_PREFIX}/opt/coreutils/libexec/gnuman:$MANPATH"
fi

export PIPX_PATH="${HOME}/.local/bin"

export ZSH_HIGHLIGHT_HIGHLIGHTERS_DIR=${HOMEBREW_PREFIX:-/usr}/share/zsh-syntax-highlighting/highlighters

# GNU dircolors: from coreutils' gnubin on macOS, native on Linux. -b forces
# Bourne-shell output rather than guessing from $SHELL.
if hash dircolors 2> /dev/null && [[ -r ~/.dircolors ]]; then
  eval "$(dircolors -b ~/.dircolors)"
fi
