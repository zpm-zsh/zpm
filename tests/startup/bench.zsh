#!/usr/bin/env zsh
# Usage: zsh tests/startup/bench.zsh [plugins] [runs]
# Times the startup of an interactive zsh that loads empty plugins with zpm, that is, the
# cost of zpm itself: cold, without a cache, and warm, with one. Uses a temporary directory,
# not your plugins, cache or ~/.zshrc.
zmodload zsh/datetime

local repo="${0:A:h:h:h}" root="$(mktemp -d)"
integer plugins=${1:-50} runs=${2:-10} i

unset TMUX ZSH_TMP_DIR ZSH_DATA_HOME ZSH_CACHE_HOME
export XDG_RUNTIME_DIR="${root}/run" XDG_DATA_HOME="${root}/data" XDG_CACHE_HOME="${root}/cache"
export ZDOTDIR="${root}/zdotdir"
local dir="${XDG_DATA_HOME}/zsh/plugins"
mkdir -p "${XDG_RUNTIME_DIR}" "${ZDOTDIR}" "${dir}/zpm-zsh---helpers"

local -a specs
for (( i = 1; i <= plugins; i++ )); do
  mkdir "${dir}/bench---p${i}"
  print -r -- ':' >| "${dir}/bench---p${i}/p${i}.plugin.zsh"
  specs+=( "bench/p${i}" )
done
print -r -- "source ${(q)repo}/zpm.zsh; zpm load ${specs}" >| "${ZDOTDIR}/.zshrc"

# Prints the median time of <runs> startups, running <command> before each.
bench() {
  local label="$1" before="$2" start
  local -a times
  for (( i = 1; i <= runs; i++ )); do
    eval "$before"
    start=$EPOCHREALTIME
    zsh -d -i -c exit </dev/null >/dev/null 2>&1
    times+=( $(( (EPOCHREALTIME - start) * 1000 )) )
  done
  times=( ${(on)times} )
  printf '%s: %.1f ms\n' "$label" "${times[runs / 2 + 1]}"
}

print -r -- "zpm with ${plugins} empty plugins, median of ${runs}, zsh ${ZSH_VERSION}"
zsh -d -i -c exit </dev/null >/dev/null 2>&1
bench 'cold' 'command rm -rf "${XDG_RUNTIME_DIR}"/*(N)'
zsh -d -i -c '@zpm-background-initialization; @zpm-compile' </dev/null >/dev/null 2>&1
bench 'warm' ':'

command rm -rf "$root"
