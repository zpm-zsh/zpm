#!/usr/bin/env zsh
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

sandbox="$(mktemp -d)"
{
  export ZSH_TMP_DIR="${sandbox}/tmp"
  export ZSH_DATA_HOME="${sandbox}/data"
  export ZSH_CACHE_HOME="${sandbox}/cache"
  export _ZPM_CACHE="${ZSH_TMP_DIR}/zpm-cache.zsh"
  export _ZPM_CACHE_ASYNC="${ZSH_TMP_DIR}/zpm-cache-async.zsh"
  export _ZPM_COMPDUMP="${ZSH_CACHE_HOME}/zcompdump"
  mkdir -p "${ZSH_TMP_DIR}" "${ZSH_DATA_HOME}" "${ZSH_CACHE_HOME}"

  # Create dummy cache files
  touch "${_ZPM_CACHE}" "${_ZPM_CACHE_ASYNC}" "${_ZPM_COMPDUMP}"

  # Create a dummy plugin directory in fpath with .git hierarchy
  plugin_dir="${sandbox}/fake-plugin"
  mkdir -p "${plugin_dir}/.git/refs/heads"
  echo "ref: refs/heads/master" > "${plugin_dir}/.git/HEAD"
  echo "dummy-hash" > "${plugin_dir}/.git/refs/heads/master"
  echo "echo 'hello'" > "${plugin_dir}/fake-plugin.zsh"
  echo "cp a b" > "${plugin_dir}/fake-autoload"

  # A plugin whose directory is NOT in fpath, but whose file the generated cache sources.
  # This is the zpm-zsh/helpers case: it is loaded in lib/imperative.zsh before the
  # auto-zcompiling `source` override exists, so nothing else ever compiles it.
  sourced_dir="${sandbox}/sourced-plugin"
  mkdir -p "${sourced_dir}"
  echo "echo 'sync'" > "${sourced_dir}/sourced.plugin.zsh"
  echo "sourced-fn() { cp a b }" >> "${sourced_dir}/sourced.plugin.zsh"
  echo "echo 'async'" > "${sourced_dir}/sourced-async.plugin.zsh"
  typeset -Ag _ZPM_file_for_source=( '@dir/sourced' "${sourced_dir}/sourced.plugin.zsh" )
  typeset -Ag _ZPM_file_for_async_source=( '@dir/sourced-async' "${sourced_dir}/sourced-async.plugin.zsh" )

  fpath=("${plugin_dir}" "${_ZPM_DIR}/functions" $fpath)
  autoload -Uz @zpm-compile

  # Run @zpm-compile with GLOB_DOTS enabled
  # @zpm-compile runs in the user's interactive shell, where aliases are defined.
  setopt GLOB_DOTS
  alias cp='cp -i'
  @zpm-compile
  unalias cp

  assert_eq '1' "$([[ -f "${plugin_dir}/fake-plugin.zsh.zwc" ]] && echo 1 || echo 0)" 'plugin file was compiled to zwc'
  assert_eq '0' "$([[ -f "${plugin_dir}/.git/refs/heads/master.zwc" ]] && echo 1 || echo 0)" '.git/refs/heads/master was NOT compiled'
  assert_eq '0' "$([[ -f "${plugin_dir}/.git/HEAD.zwc" ]] && echo 1 || echo 0)" '.git/HEAD was NOT compiled'

  # fpath files are autoloaded with -U; a .zwc compiled with the user's aliases
  # would bake them into the function body anyway.
  assert_eq 'cp a b' "$(
    alias cp='cp -i'
    fpath=("${plugin_dir}" $fpath)
    autoload -Uz fake-autoload
    autoload +X fake-autoload
    print -r -- "${functions[fake-autoload]//$'\t'/}"
  )" 'user aliases are not expanded into compiled fpath functions'

  # The cache sources these by path, so they must be byte-compiled or every warm start
  # re-parses them.
  assert_eq '1' "$([[ -f "${sourced_dir}/sourced.plugin.zsh.zwc" ]] && echo 1 || echo 0)" \
    'sync plugin file sourced by the cache was compiled'
  assert_eq '1' "$([[ -f "${sourced_dir}/sourced-async.plugin.zsh.zwc" ]] && echo 1 || echo 0)" \
    'async plugin file sourced by the cache was compiled'
  # A plugin's code is the plugin author's, not the user's: compiling it in the user's
  # shell must not bake the user's aliases into it.
  assert_eq 'cp a b' "$(zsh -f -c 'source "$1"; print -r -- "${functions[sourced-fn]//$'"'\\t'"'/}"' \
    zsh "${sourced_dir}/sourced.plugin.zsh" 2>/dev/null | tail -1)" \
    'user aliases are not expanded into compiled sourced plugin files'
} always {
  # run.zsh sources every test into one shell: leaving sandbox paths in the global
  # accumulators would hand them to whichever later test reads them.
  _ZPM_file_for_source=()
  _ZPM_file_for_async_source=()
  [[ -n "${sandbox}" ]] && rm -rf "${sandbox}"
}
