#!/usr/bin/env zsh
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}

# @zpm-clean wipes the cache and restarts the shell: stand in for it and the helper.
() {
  local fpath=("${_ZPM_DIR}/functions" $fpath)
  local -A _ZPM_plugins_full=( @zpm @zpm u/a 'u/a,async' )
  local -a upgraded
  local cleaned=0
  @zpm-launch-plugin-helper() { shift; upgraded=( "$@" ) }
  @zpm-clean() { cleaned=1 }
  autoload -Uz +X @zpm-upgrade

  @zpm-upgrade u/a
  assert_eq 'u/a,async' "${upgraded[*]}" 'upgrade passes the full spec of a loaded plugin'
  assert_eq '1' "${cleaned}" 'upgrade cleans the cache'

  upgraded=() cleaned=0
  @zpm-upgrade u/a u/typo 2>/dev/null
  assert_eq '1' "$?" 'upgrade of an unknown plugin fails'
  assert_eq '' "${upgraded[*]}" 'upgrade of an unknown plugin upgrades nothing'
  assert_eq '0' "${cleaned}" 'upgrade of an unknown plugin keeps the cache'
  assert_match 'u/typo' "$(@zpm-upgrade u/typo 2>&1)" 'upgrade names the unknown plugin'

  unfunction @zpm-launch-plugin-helper @zpm-clean @zpm-upgrade
}
