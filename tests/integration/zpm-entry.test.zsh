#!/usr/bin/env zsh
# zpm.zsh as a user's .zshrc sources it: where the cache lives, which cache is used,
# and what happens when the cache directory cannot be trusted.
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

() {
  local sandbox="$(mktemp -d)"
  {
    local data="${sandbox}/data"
    mkdir -p "${data}/plugins/zpm-zsh---helpers" "${sandbox}/run" "${sandbox}/tmp"

    # Stands in for zpm-zsh/helpers: the cache depends on the conditions it sets.
    print -r -- 'typeset -Ag is; is[linux]=1 is[ssh]=0; [[ -n "$FAKE_SSH" ]] && is[ssh]=1' \
      >| "${data}/plugins/zpm-zsh---helpers/helpers.plugin.zsh"

    local runner="${sandbox}/runner.zsh"
    print -r -- 'source "$1"
print -r -- "TMP=$ZSH_TMP_DIR"
print -r -- "CACHE=$_ZPM_CACHE"
print -r -- "RUNNER=$_zpm_parallel_launcher"
print -r -- "HELPERS=${+_ZPM_plugins_full[zpm-zsh/helpers]}"' >| "${runner}"

    # Runs zpm.zsh in a fresh shell. Earlier tests export ZSH_TMP_DIR and friends.
    start() {
      env -u ZSH_TMP_DIR -u _ZPM_CACHE -u _ZPM_CACHE_ASYNC -u _ZPM_PLUGINS_DIR -u _ZPM_PARALLEL_RUNNER \
        ZSH_DATA_HOME="${data}" ZSH_CACHE_HOME="${sandbox}/cache" TMPDIR="${sandbox}/tmp" "$@" \
        zsh -f "${runner}" "${_ZPM_DIR}/zpm.zsh" 2>&1
    }

    local out tmp
    out="$(start XDG_RUNTIME_DIR="${sandbox}/run")"
    tmp="${sandbox}/run/zsh-${UID}"
    assert_match "TMP=${tmp}"$'\n' "${out}" 'ZSH_TMP_DIR defaults to $XDG_RUNTIME_DIR/zsh-$UID'
    assert_eq '700' "$(stat -c %a "${tmp}" 2>/dev/null || stat -f %Lp "${tmp}")" 'ZSH_TMP_DIR is private'
    assert_match "RUNNER=xargs|RUNNER=parallel|RUNNER=rush" "${out}" 'cold start detects a parallel runner'

    # One cache per set of conditions: switching between them reuses each cache
    # instead of wiping the directory.
    print -r -- 'print CACHE-LOCAL' >| "${tmp}/zpm-cache-linux.zsh"
    print -r -- 'print CACHE-SSH' >| "${tmp}/zpm-cache-linux-ssh.zsh"
    assert_match 'CACHE-LOCAL' "$(start XDG_RUNTIME_DIR="${sandbox}/run")" 'local session uses its cache'
    assert_match 'CACHE-SSH' "$(start XDG_RUNTIME_DIR="${sandbox}/run" FAKE_SSH=1)" 'ssh session uses its cache'
    assert_match 'CACHE-LOCAL' "$(start XDG_RUNTIME_DIR="${sandbox}/run")" 'local cache survives an ssh session'

    # A cache directory that is a symlink (or not ours) may hold anyone's code.
    mkdir -p "${sandbox}/run2" "${sandbox}/evil"
    print -r -- 'print EVIL' >| "${sandbox}/evil/zpm-cache-linux.zsh"
    ln -s "${sandbox}/evil" "${sandbox}/run2/zsh-${UID}"
    out="$(start XDG_RUNTIME_DIR="${sandbox}/run2")"
    assert_eq '0' "$([[ "${out}" == *EVIL* ]] && echo 1 || echo 0)" 'cache in a symlinked directory is not sourced'
    assert_match "TMP=${sandbox}/tmp/zsh-${UID}\\." "${out}" 'falls back to a fresh private directory'
    assert_match 'zpm: ' "${out}" 'warns about the untrusted directory'

    # An unknown runner must not abort zpm.zsh half-way.
    out="$(start XDG_RUNTIME_DIR="${sandbox}/run3" _ZPM_PARALLEL_RUNNER=bogus)"
    assert_match 'RUNNER=xargs' "${out}" 'unknown runner falls back to xargs'
    assert_match 'HELPERS=1' "${out}" 'unknown runner: initialization continues'
    assert_match 'bogus' "${out}" 'unknown runner: warns'
  } always {
    unfunction start 2>/dev/null
    command rm -rf "${sandbox}"
  }
}
