#!/usr/bin/env zsh
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: "${_ZPM_DIR:=${0:A:h:h:h}}"

# A cold start loads every plugin, so a subshell per getter call adds up: each getter must
# run in the shell that called zpm load.
() {
  local root="$1" out
  mkdir -p "${root}/data/zsh/plugins/u---foo/"{functions,bin} "${root}/run"
  : >| "${root}/calls"
  print -r -- 'typeset -g foo_loaded=1' >| "${root}/data/zsh/plugins/u---foo/foo.plugin.zsh"

  out="$(
    env -u TMUX -u ZSH_TMP_DIR -u ZSH_DATA_HOME -u ZSH_CACHE_HOME \
      XDG_RUNTIME_DIR="${root}/run" XDG_DATA_HOME="${root}/data" XDG_CACHE_HOME="${root}/cache" \
      zsh -f -c '
        # zpm-zsh/helpers is not installed here; an existing directory keeps zpm off the network
        mkdir -p "$XDG_DATA_HOME/zsh/plugins/zpm-zsh---helpers"
        source "$1/zpm.zsh"
        typeset -g calls="$2/calls"
        for getter in name path basename functions-path bin-path file-path autoload; do
          getter="@zpm-get-plugin-$getter"
          autoload +X -Uz "$getter"
          functions[_real_$getter]="$functions[$getter]"
          functions[$getter]="print -r -- \"$getter \$ZSH_SUBSHELL\" >> \"\$calls\"; _real_$getter \"\$@\""
        done
        zpm load u/foo,autoload:foo_fn
        print -r -- "loaded=$foo_loaded reply=${+REPLY}"
      ' zsh "${_ZPM_DIR:a}" "$root" 2>&1
  )"

  assert_eq 'loaded=1 reply=0' "$out" 'plugin loads and REPLY does not leak'
  local -a calls=( "${(@f)$(<${root}/calls)}" )
  local -aU names=( "${calls[@]% *}" )
  assert_eq 7 "$#names" 'every getter on the load path was called'
  assert_eq '' "${(j:, :)calls:#* 0}" 'no getter runs in a subshell'

  command rm -rf "$root"
} "$(mktemp -d)"
