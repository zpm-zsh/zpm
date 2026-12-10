#!/usr/bin/env zsh
# zpm runs in the user's interactive shell: its loop variables must not become globals.
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

() {
  local sandbox="$(mktemp -d)"
  {
    local plugin="${sandbox}/leakplug"
    mkdir -p "${plugin}/functions" "${plugin}/bin"
    print -r -- 'true' >| "${plugin}/functions/leakfn"
    print -r -- 'true' >| "${plugin}/bin/leakbin"
    print -r -- 'true' >| "${plugin}/leakplug.plugin.zsh"

    # A fresh shell, so globals leaked by tests sourced earlier do not hide new leaks.
    local runner="${sandbox}/runner.zsh"
    print -r -- '
fpath=("$_ZPM_DIR/functions" $fpath)
autoload -Uz compinit
source "$_ZPM_DIR/lib/init.zsh"
typeset -gA _ZPM_plugins_full=( @zpm @zpm )
typeset -g _zpm_parallel_format="%s\0" _zpm_parallel_launcher="xargs -0 -I{}" _zpm_parallel_item="{}"
typeset -gA is=( linux 1 )
compinit -i -d "$_ZPM_COMPDUMP"
@zpm-clean() { print CLEAN }
local -a before=( ${(k)parameters} )
zpm load "@dir/leakplug,origin:$1,autoload:leakfn" >/dev/null
@zpm-background-initialization >/dev/null
CLICOLOR=0 zpm info @dir/leakplug >/dev/null
PAGER=cat zpm readme @zpm >/dev/null
@zpm-launch-plugin-helper() { : }
zpm upgrade @dir/leakplug >/dev/null
_arguments() { return 1 }
_describe() { : }
words=( zpm load "" ) CURRENT=3
autoload -Uz +X _zpm && _zpm
local -a after=( ${(k)parameters} )
print -r -- ${(o)after:|before}' >| "${runner}"

    local leaked="$(
      ZSH_TMP_DIR="${sandbox}/tmp" ZSH_DATA_HOME="${sandbox}/data" ZSH_CACHE_HOME="${sandbox}/cache" \
      _ZPM_PLUGINS_DIR="${sandbox}/data/plugins" _ZPM_CACHE="${sandbox}/tmp/zpm-cache.zsh" \
      _ZPM_CACHE_ASYNC="${sandbox}/tmp/zpm-cache-async.zsh" _ZPM_COMPDUMP="${sandbox}/cache/zcompdump" \
      _ZPM_DIR="${_ZPM_DIR}" CLICOLOR=0 \
      zsh -f -c 'mkdir -p "$ZSH_TMP_DIR/functions" "$ZSH_TMP_DIR/bin" "$_ZPM_PLUGINS_DIR" "$ZSH_CACHE_HOME"; source "$@"' \
        zsh "${runner}" "${plugin}" 2>/dev/null
    )"

    # _ZPM_CP_FLAGS caches a probe on purpose; c is the colour table zpm-info prints with;
    # words/CURRENT stand in for compsys; before/after belong to the runner; _comp_assocs
    # is compinit's, which @zpm-background-initialization runs.
    local -a allowed=( _ZPM_CP_FLAGS c words CURRENT before after _comp_assocs )
    local -a got=( ${=leaked} )
    local -a leaks=( ${got:|allowed} )
    assert_eq '' "${leaks[*]}" 'zpm load, info, readme, upgrade and completion leak no globals'
  } always {
    command rm -rf "${sandbox}"
  }
}
