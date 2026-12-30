#!/usr/bin/env zsh
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

sandbox="$(mktemp -d)"
{
  export ZSH_TMP_DIR="${sandbox}/tmp"
  export ZSH_DATA_HOME="${sandbox}/data"
  export ZSH_CACHE_HOME="${sandbox}/cache"
  export _ZPM_PLUGINS_DIR="${ZSH_DATA_HOME}/plugins"
  mkdir -p "${ZSH_TMP_DIR}" "${_ZPM_PLUGINS_DIR}" "${ZSH_CACHE_HOME}"

  fpath=("${_ZPM_DIR}/functions" $fpath)
  source "${_ZPM_DIR}/lib/init.zsh"

  declare -Ag _ZPM_plugins_full=( '@zpm' '@zpm' )
  declare -g _zpm_parallel_format='%s\0' _zpm_parallel_launcher='xargs -0 -I{}' _zpm_parallel_item='{}'

  # Test zpm info
  local info_output="$(zpm-info @zpm)"
  assert_match 'Plugin:' "$info_output" 'zpm-info outputs plugin name'
  assert_match 'Type:' "$info_output" 'zpm-info outputs plugin type'

  # Test zpm readme
  local readme_output="$(PAGER=cat zpm-readme @zpm)"
  assert_match 'ZPM' "$readme_output" 'zpm-readme outputs README content'

  # Test zpm link for a directory under $HOME, which the printed hint abbreviates
  local local_plugin_dir="${sandbox}/my-local-plugin"
  mkdir -p "${local_plugin_dir}"
  touch "${local_plugin_dir}/my-local-plugin.plugin.zsh"
  local link_output="$(HOME="${sandbox}" zpm-link "${local_plugin_dir}")"
  assert_match 'Linked and loaded plugin' "$link_output" 'zpm-link links local plugin directory'
  assert_eq "${local_plugin_dir:A}" "$(cd "${_ZPM_PLUGINS_DIR}/@dir---my-local-plugin" 2>/dev/null && pwd -P)" \
    'zpm-link: the link points at the real directory'
  assert_match 'zpm load "@dir/my-local-plugin,origin:\$HOME/my-local-plugin"' "$link_output" \
    'zpm-link: the hint for ~/.zshrc uses $HOME'
  ln -s "${sandbox}" "${sandbox}/home-link"
  assert_match 'zpm load "@dir/my-local-plugin,origin:\$HOME/my-local-plugin"' \
    "$(HOME="${sandbox}/home-link" zpm-link "${local_plugin_dir}")" \
    'zpm-link: the hint uses $HOME when $HOME is a symlink'

  # Arguments reach extension commands unchanged, empty ones included
  (( ${+functions[is-callable]} )) || is-callable() { (( ${+functions[$1]} || ${+commands[$1]} )) }
  zpm-test-args() { print -r -- "$#" }
  assert_eq '3' "$(zpm test-args '' 'a b' '')" 'zpm passes empty arguments to zpm-<cmd>'
  unfunction zpm-test-args

  # Test zpm dispatcher with info and list
  local list_output="$(zpm list)"
  assert_match 'Plugin:' "$list_output" 'zpm list dispatches to zpm-info'
} always {
  [[ -n "${sandbox}" ]] && rm -rf "${sandbox}"
}
