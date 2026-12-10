#!/usr/bin/env zsh
# Zsh Plugin Standard compatibility
# 0 – the plugin manager provides the ZERO parameter,
# f - … supports the functions subdirectory,
# b - … supports the bin subdirectory,
# u - … the unload function,
# U - … the @zsh-plugin-run-on-unload call,
# p – … the @zsh-plugin-run-on-update call,
# i – … the zsh_loaded_plugins activity indicator,
# P – … the ZPFX global parameter,
# s – … the PMSPEC global parameter itself (i.e.: should be always present).
typeset -g PMSPEC="0fbs"

0="${${ZERO:-${0:#$ZSH_ARGZERO}}:-${(%):-%N}}"
0="${${(M)0:#/*}:-$PWD/$0}"
typeset -g _ZPM_DIR="${0:h}"

# The caches here are sourced on every start, so the directory must be ours alone.
export ZSH_TMP_DIR="${ZSH_TMP_DIR:-${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/zsh-${UID}}"
[[ -e "${ZSH_TMP_DIR}" || -L "${ZSH_TMP_DIR}" ]] || mkdir -m 700 -p "${ZSH_TMP_DIR}"
if [[ ! -d "${ZSH_TMP_DIR}" || ! -O "${ZSH_TMP_DIR}" || -L "${ZSH_TMP_DIR}" ]]; then
  print -u2 "zpm: '${ZSH_TMP_DIR}' is not a directory owned by you, using a new private one"
  ZSH_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/zsh-${UID}.XXXXXX")"
fi

export ZSH_DATA_HOME="${ZSH_DATA_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zsh}"
_ZPM_PLUGINS_DIR="${ZSH_DATA_HOME}/plugins"
_ZPM_PLUGIN_DIR="${ZSH_DATA_HOME}/plugins/@zpm"

export ZSH_CACHE_HOME="${ZSH_CACHE_HOME:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh}"
_ZPM_COMPDUMP="${ZSH_CACHE_HOME}/zcompdump-${ZSH_VERSION}"

fpath=("${_ZPM_DIR}/functions" "${ZSH_TMP_DIR}/functions" $fpath)
export PATH="${ZSH_TMP_DIR}/bin:$PATH"
typeset -gaU path fpath

autoload -Uz compinit

# zpm-zsh/helpers sets the conditions `zpm if` tests, so each set of them gets its own
# cache: switching between, say, a local and an ssh session does not rebuild either.
typeset -g _ZPM_HELPERS_FILE="${_ZPM_PLUGINS_DIR}/zpm-zsh---helpers/helpers.plugin.zsh"
if [[ -f "${_ZPM_HELPERS_FILE}" ]]; then
  (){ local ZERO="$1"; source "$1"; } "${_ZPM_HELPERS_FILE}"
fi
typeset -g _ZPM_CACHE_KEY="${(j:-:)${(@ok)is[(R)1]}}"
_ZPM_CACHE="${ZSH_TMP_DIR}/zpm-cache-${_ZPM_CACHE_KEY}.zsh"
_ZPM_CACHE_ASYNC="${ZSH_TMP_DIR}/zpm-cache-async-${_ZPM_CACHE_KEY}.zsh"

if [[ -f "${_ZPM_CACHE}" ]]; then
  source "${_ZPM_CACHE}"
else
  eval "$(<${_ZPM_DIR}/lib/init.zsh)"
  eval "$(<${_ZPM_DIR}/lib/imperative.zsh)"
fi
