#!/usr/bin/env zsh
# The generated caches must work from any directory name, and loading the async cache
# must not lose what the sync cache set up.
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

sandbox="$(mktemp -d)"
{
  export ZSH_TMP_DIR="${sandbox}/it's tmp"
  export ZSH_DATA_HOME="${sandbox}/data"
  export ZSH_CACHE_HOME="${sandbox}/cache"
  export _ZPM_PLUGINS_DIR="${ZSH_DATA_HOME}/plugins"
  export _ZPM_CACHE="${ZSH_TMP_DIR}/zpm-cache.zsh"
  export _ZPM_CACHE_ASYNC="${ZSH_TMP_DIR}/zpm-cache-async.zsh"
  export _ZPM_COMPDUMP="${ZSH_CACHE_HOME}/zcompdump"
  mkdir -p "${ZSH_TMP_DIR}/functions" "${ZSH_TMP_DIR}/bin" "${_ZPM_PLUGINS_DIR}" "${ZSH_CACHE_HOME}"

  fpath=("${_ZPM_DIR}/functions" $fpath)
  autoload -Uz compinit
  source "${_ZPM_DIR}/lib/init.zsh"

  _ZPM_autoload=()
  _ZPM_plugins_for_source=()
  _ZPM_plugins_for_async_source=()
  _ZPM_file_for_source=()
  _ZPM_file_for_async_source=()
  declare -Ag _ZPM_plugins_full=( '@zpm' '@zpm' )
  declare -g _zpm_parallel_format _zpm_parallel_launcher _zpm_parallel_item

  local plugin="${_ZPM_PLUGINS_DIR}/@dir---quoted"
  mkdir -p "${plugin}/functions"
  print -r -- 'true' >| "${plugin}/functions/quoted-fn"
  print -r -- 'true' >| "${plugin}/functions/quoted-fn2"
  print -r -- 'typeset -g ZPM_QUOTED_LOADED=1' >| "${plugin}/quoted.plugin.zsh"

  @zpm-load-plugins '@dir/quoted,async,autoload:quoted-fn:quoted-fn2'
  typeset -A is=( linux 1 )
  @zpm-background-initialization

  # Runs the scheduled commands right away, in order, as the prompt would.
  local runner="${sandbox}/warm.zsh"
  print -r -- '
fpath=("$_ZPM_DIR/functions" $fpath)
autoload -Uz compinit
typeset -a _sched
sched() { shift; _sched+=( "$*" ) }
zle() { return 1 }
source "$_ZPM_CACHE"
while (( $#_sched )); do
  local cmd="$_sched[1]"; shift _sched; eval "$cmd"
done
print -r -- "LOADED=${ZPM_QUOTED_LOADED-}"
print -r -- "AUTOLOAD=${(j:,:)_ZPM_autoload}"' >| "${runner}"

  local out="$(_ZPM_DIR="${_ZPM_DIR}" zsh -f "${runner}" 2>&1)"
  assert_match 'LOADED=1' "${out}" 'async cache is found under a directory with a quote and a space'
  assert_match 'AUTOLOAD=quoted-fn,quoted-fn2' "${out}" 're-sourcing lib/init.zsh keeps _ZPM_autoload'
} always {
  _ZPM_autoload=()
  _ZPM_plugins_for_source=()
  _ZPM_plugins_for_async_source=()
  _ZPM_file_for_source=()
  _ZPM_file_for_async_source=()
  [[ -n "${sandbox}" ]] && command rm -rf "${sandbox}"
}
