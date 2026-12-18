#!/usr/local/bin/zsh

mkd() {
  mkdir -p "$@"
  cd "$@" || exit
}

ghash() {
  git rev-parse --short head
}

# List repo clones under the source dir: org/repo or org/group/repo. The depth
# limit keeps out nested clones such as those in .terragrunt-cache.
_repo_dirs() {
  local src_dir

  src_dir="${HOME}/code/src/github"
  if [ ! -d "${src_dir}" ]; then
    src_dir="${HOME}/code/src/github.com"
  fi

  fd --no-ignore --hidden --max-depth 4 --type d --glob ".git" \
    "${src_dir}" --exec dirname 2>/dev/null
}

repocd() {
  local query repo_dirs

  query="${1}"
  repo_dirs=$(_repo_dirs)

  if [ -z "${query}" ]; then
    cd "$(echo "${repo_dirs}" | fzf)" || false
  else
    cd "$(echo "${repo_dirs}" | ag "${query}" | fzf)" || false
  fi
}

function gdef() {

  default_branch="$(\
    git remote show origin \
    | sed -n '/HEAD branch/s/.*: //p' \
  )"

  current_branch="$(git rev-parse --abbrev-ref HEAD)"

  git checkout "${default_branch}"
  git fetch origin
  git pull origin "${default_branch}"
  if [ "${default_branch}" != "${current_branch}" ]; then
    git branch --delete "${current_branch}"
  fi

  git remote prune origin
}

function defang() {
  case "$1" in
    "-r") echo "$2" | sed 's/hxxp/http/g' | sed 's/\[:\/\/\]/:\/\//g' | sed 's/\[\.\]/\./g' | tee >(clipcopy) ;;
    *) echo "$1" | sed 's/http/hxxp/g' | sed 's/:\/\//\[:\/\/\]/g' | sed 's/\./[\.]/g' | tee >(clipcopy) ;;
  esac
}

function brewdump() {
  brewfile_realpath="$(realpath "${HOME}/Brewfile")"

  brew bundle dump --force --file "${brewfile_realpath}"
  sed -i '' '/^mas /d' "${brewfile_realpath}"
  sed -i '' '/^go /d' "${brewfile_realpath}"
  sed -i '' '/^uv /d' "${brewfile_realpath}"
}

create-volume-snapshot() {
  local pvc_name
  local namespace
  local snapshot_name

  pvc_name="${1}"
  namespace="${2}"
  snapshot_name="${3}"

  if [[ -z "${pvc_name}" || -z "${namespace}" || -z "${snapshot_name}" ]]; then
    echo "Usage: create_volume_snapshot <pvc_name> <namespace> <snapshot_name>"
    return 1
  fi

  cat <<EOF | kubectl apply -f -
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshot
metadata:
  name: ${snapshot_name}
  namespace: ${namespace}
spec:
  volumeSnapshotClassName: csi-aws-ebs-delete-vsc
  source:
    persistentVolumeClaimName: ${pvc_name}
EOF

  echo "VolumeSnapshot '${snapshot_name}' for PVC '${pvc_name}' in namespace '${namespace}' created."
}

function _kube_list_pods() {
  kubectl get pods --all-namespaces \
    --output go-template='{{range .items}}{{.metadata.name}}:{{.metadata.namespace}}:{{.status.phase}}{{"\n"}}{{end}}' \
  | sort -k 2 -k 1 -t:
}

function podshell () {
    local cmd pod pod_name namespace containers container

    cmd="${1}"
    pod=$(_kube_list_pods | fzf --prompt="Select pod: ")
    pod_name=$(echo "${pod}" | cut -d: -f1)
    namespace=$(echo "${pod}" | cut -d: -f2)

    # Get containers for the selected pod
    containers=$(kubectl --namespace "${namespace}" get pod "${pod_name}" \
        -o jsonpath='{.spec.containers[*].name}' | tr ' ' '\n')

    # If more than one container, prompt for selection
    container_count=$(echo "${containers}" | wc -l | tr -d ' ')
    if [[ "${container_count}" -gt 1 ]]; then
        container=$(echo "${containers}" | fzf --prompt="Select container: ")
    else
        container="${containers}"
    fi

    kubectl --namespace "${namespace}" exec -it "${pod_name}" \
        -c "${container}" -- "${cmd:-bash}"
}

tfclean() {
  \find . \
  -type d -name '.terragrunt-cache' -prune -exec rm -rf {} + \
  -o -type f -name '.terraform.lock.hcl' -delete
}

prs-by-date() {
  local today opened closed

  today="${1}"

  if [ -z "${today}" ]; then
    today="$(date +%F)"
  fi

  opened="$(gh search prs --author=@me --created="$today" --limit 100 --json url,title -- -user:maxmanders)"
  closed="$(gh search prs --author=@me --closed="$today" --limit 100 --json url,title -- -user:maxmanders)"

  jq -rn --argjson opened "$opened" --argjson closed "$closed" '
    ($opened | map({url, title, opened: true}))
    + ($closed | map({url, title, closed: true}))
    | group_by(.url)
    | map(
        .[0] as $f
        | {
            url:    $f.url,
            title:  $f.title,
            opened: (map(.opened) | any),
            closed: (map(.closed) | any)
          }
      )
    | sort_by(.url)
    | (
        ["| Status | PR | Title |",
         "| --- | --- | --- |"]
        + (
          map(
            ([ (if .opened then "opened" else empty end),
               (if .closed then "closed" else empty end) ] | join("+")) as $status
            | ( .url | capture("github\\.com/(?<r>[^/]+/[^/]+)/pull/(?<n>[0-9]+)")
                    | "\(.r)#\(.n)" ) as $pr
            | ( .title | gsub("\\|"; "\\|") ) as $title
            | "| \($status) | \($pr) | \($title) |"
          )
        )
      )
    | .[]
  '
}

# tmux session manager
tm() {
  emulate -L zsh
  setopt local_options pipe_fail

  # --- 1. Pick a directory -------------------------------------------------
  local dir
  dir=$(_repo_dirs | fzf) || false

  [[ -z "${dir}" ]] && return 0
  dir="${dir:A}"
  [[ -d "${dir}" ]] || { print -ru2 "tm: not a directory: ${dir}"; return 1 }

  # --- 2. tmux-safe session name (strip '.' and ':' target separators) -----
  local name="${${dir:t}//[.:]/_}"

  # --- 3. Build the session only if it doesn't already exist ---------------
  if ! tmux has-session -t="${name}" 2>/dev/null; then
    tmux new-session -d -s "${name}" -c "${dir}" -n main
    tmux send-keys -t "${name}:main" 'nvim' C-m

    pane_0="$(tmux display-message -t "${name}:main" -p '#{pane_id}')"
    pane_1="$(tmux split-window -t "${name}:main" -h -l '35%' -c "${dir}" -P -F '#{pane_id}')"
    pane_2="$(tmux split-window -t "${pane_1}" -v -l '50%' -c "${dir}")"
  fi

  # --- 4. Enter the session ------------------------------------------------
  if [[ -n "${TMUX}" ]]; then
    tmux switch-client -t "${name}"
  else
    tmux attach-session -t "${name}"
  fi
}

# kill tmux sessions interactively
tk() {
  tmux list-sessions -F '#{session_name}' | fzf --multi | while read -r s; do
    tmux kill-session -t "${s}"
  done
}

# jump to a tmux pane across all sessions, optionally filtered by command
tpane() {
  emulate -L zsh

  local target
  target=$(
    tmux list-panes -a -F '#{session_name}:#{window_index}.#{pane_index}	#{pane_current_command}	#{pane_current_path}' \
    | grep -i -- "${1:-.}" \
    | fzf --delimiter='\t' --preview 'tmux capture-pane -ep -t {1}' \
    | cut -f1
  ) || return

  [[ -z "${target}" ]] && return 0

  if [[ -n "${TMUX}" ]]; then
    tmux switch-client -t "${target}"
  else
    tmux attach-session -t "${target}"
  fi
}

ec2-ip-to-name() {
  local ip_address="${1}"

  aws ec2 describe-instances \
    --filters "Name=network-interface.addresses.private-ip-address,Values=${ip_address}" \
    --query "Reservations[].Instances[].{ID:InstanceId,Name:Tags[?Key=='Name']|[0].Value}" \
    --output text
}

ec2-name-to-ip() {
  local pattern="$1"

  aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=*${pattern}*" "Name=instance-state-name,Values=running,stopped" \
    --query "Reservations[].Instances[].{Name:Tags[?Key=='Name']|[0].Value,State:State.Name,IPs:NetworkInterfaces[].PrivateIpAddresses[].PrivateIpAddress}" \
    --output json | jq -r '.[] | "\(.Name) [\(.State)]: \(.IPs | join(", "))"'
}

# Clean up a worktree once its branch has been merged upstream: remove the
# worktree, return to the project root, pull, and force-delete the local
# branch (-D, since a squash-merged branch never shows as merged to -d).
#
# Note: deliberately doesn't shell out to `git-wt root` — that command
# refuses to run unless your cwd is already inside a feature worktree, which
# it no longer is right after `git-wt rm` auto-cd's you out of it.
wt-done() {
  emulate -L zsh

  local feature="$1"
  if [[ -z "${feature}" ]]; then
    print -u2 "usage: wt-done <feature>"
    return 1
  fi

  local toplevel common project_root
  toplevel=$(command git rev-parse --path-format=absolute --show-toplevel 2>/dev/null) || {
    print -u2 "wt-done: not inside a git repository"
    return 1
  }
  common=$(command git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
  [[ "${common}" == /* ]] || common="${toplevel}/${common}"
  if [[ "${common:t}" == ".git" ]]; then
    project_root="${common:h}"
  else
    project_root="${common}"
  fi

  git-wt rm "${feature}" || return 1
  builtin cd -- "${project_root}" || return 1
  git pull || return 1
  git branch -D "${feature}"
}

# Move uncommitted changes (including untracked files) on the current branch
# into a feature worktree: stash them, create-or-switch to the worktree, then
# pop. A no-op stash/pop if there's nothing to move — it just creates/switches.
wt-move() {
  emulate -L zsh

  local feature="$1"
  if [[ -z "${feature}" ]]; then
    print -u2 "usage: wt-move <feature>"
    return 1
  fi

  local had_changes=1
  if git diff --quiet 2>/dev/null \
    && git diff --cached --quiet 2>/dev/null \
    && [[ -z "$(git ls-files --others --exclude-standard 2>/dev/null)" ]]; then
    had_changes=0
  fi

  if (( had_changes )); then
    git stash push -u -m "wt-move: ${feature}" || return 1
  fi

  if _wt_feature_names | grep -qx -- "${feature}"; then
    git-wt switch "${feature}" || return 1
  else
    git-wt cs "${feature}" || return 1
  fi

  if (( had_changes )); then
    git stash pop || return 1
  fi
}

_wt_feature_names() {
  emulate -L zsh
  local line
  for line in ${(f)"$(git-wt list 2>/dev/null)"}; do
    [[ -n "${line%%$'\t'*}" ]] && print -r -- "${line%%$'\t'*}"
  done
}

# No `emulate -L zsh` here: it clobbers the options the completion system
# sets up (_comp_options), and _describe then matches nothing once a prefix
# has been typed.
_wt_feature_completion() {
  local -a features
  features=(${(f)"$(_wt_feature_names)"})
  (( $#features )) && _describe 'feature worktree' features
}
compdef _wt_feature_completion wt-done wt-move

list-aws-org-accounts() {
  assume --exec -- \
    aws organizations list-accounts \
    --query 'sort_by(Accounts, &Name)[].[Id,Name]' \
    --output text
}

tmux-reload-zshrc() {
  local pane cmd

  tmux list-panes -a -F '#{pane_id} #{pane_current_command}' \
  | while read -r pane cmd; do
    [[ "${cmd}" == zsh ]] && tmux send-keys -t "${pane}" C-u ' source ~/.zshrc' Enter
  done
}

# Run `terragrunt plan` with the log noise stripped, for sharing in PRs.
# -m wraps the plan in a collapsible Markdown diff block and copies it to the
# clipboard. Other args go to `terragrunt plan`, which handles its own flags
# (e.g. --source) and forwards the rest (e.g. -target=...) to terraform.
tgplan() {
  emulate -L zsh
  setopt local_options pipe_fail

  local markdown=0
  if [[ "$1" == "-m" ]]; then
    markdown=1
    shift
  fi

  local plan rc
  plan=$(
    terragrunt plan --tf-forward-stdout --no-color --non-interactive --log-level error \
      -compact-warnings "$@" 2>&1 \
    | sed -E \
        -e $'s/\x1b\\[[0-9;]*m//g' \
        -e 's/^[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3} +(STDOUT|STDERR) +(terraform|tofu): //' \
    | rg --no-config --invert-match ': (Refreshing state\.\.\.|Reading\.\.\.|Still reading\.\.\.|Read complete after)' \
    | sed -E \
        -e '/^─+$/d' \
        -e "/^Note: You didn't use the -out option/,/^\$/d" \
        -e '/./,$!d'
  )
  rc=$?

  if (( ! markdown )); then
    print -r -- "${plan}"
    return "${rc}"
  fi

  local unit summary
  unit="${PWD#$(git rev-parse --show-toplevel 2>/dev/null)/}"
  summary=$(print -r -- "${plan}" | rg --no-config --max-count 1 '^(Plan:|No changes\.|Error:)')

  # Move the +/-/~ markers to column 0 so GitHub's diff highlighting applies
  {
    print -r -- "<details><summary><code>${unit}</code>: ${summary:-plan output}</summary>"
    print
    print -r -- '```diff'
    print -r -- "${plan}" | sed -E 's/^( +)(-\/\+|\+\/-|[-+~]) /\2\1 /'
    print -r -- '```'
    print
    print -r -- '</details>'
  } | tee >(clipcopy)

  return "${rc}"
}

tm-follow() {
  local cmd=${1:?usage: tm-follow <process-name> [lines] [interval]}
  local n=${2:-5}
  local interval=${3:-2}
  local seen=' ' panes out id pcmd target

  while :; do
    panes=$(tmux list-panes -a -F '#{pane_id} #{pane_current_command} #{session_name}:#{window_index}.#{pane_index}')
    out=''
    while read -r id pcmd target; do
      if [[ $pcmd == "$cmd" ]]; then
        [[ $seen == *" $id "* ]] || seen+="$id "
        out+=$(printf '\033[1;36m== %s ==\033[0m' "$target")$'\n'
        out+=$(tmux capture-pane -p -J -t "$id" | grep -v '^[[:space:]]*$' | tail -n "$n")$'\n\n'
      elif [[ $seen == *" $id "* ]]; then
        out+=$(printf '\033[1;32m== %s == DONE\033[0m' "$target")$'\n\n'
      fi
    done <<< "$panes"
    clear
    printf '%s' "$out"
    sleep "$interval"
  done
}
