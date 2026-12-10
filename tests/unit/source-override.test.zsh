#!/usr/bin/env zsh
# lib/imperative.zsh replaces `source` while plugins load, to byte-compile what they source.
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: ${_ZPM_DIR:="${0:h:h:h}"}
_ZPM_DIR="${_ZPM_DIR:A}"

() {
  local sandbox="$(mktemp -d)"
  {
    local _ZPM_PLUGINS_DIR="${sandbox}/plugins"
    mkdir -p "${_ZPM_PLUGINS_DIR}/u---p" "${sandbox}/home"
    local inside="${_ZPM_PLUGINS_DIR}/u---p/p.plugin.zsh"
    local outside="${sandbox}/home/.zshrc"
    print -r -- 'override-fn() { cp a b }' >| "${inside}"
    print -r -- 'true' >| "${outside}"

    local out="$(
      eval "$(sed -n '/^function source() {/,/^}/p' "${_ZPM_DIR}/lib/imperative.zsh")"
      alias cp='cp -i'
      source "${inside}"
      source "${outside}"
    )"

    assert_eq '1' "$([[ -f "${inside}.zwc" ]] && echo 1 || echo 0)" 'a file under the plugins dir is compiled'
    assert_eq '0' "$([[ -f "${outside}.zwc" ]] && echo 1 || echo 0)" 'a file outside the plugins dir is not compiled'
    assert_eq 'cp a b' "$(zsh -f -c 'source "$1"; print -r -- "${functions[override-fn]//$'"'\\t'"'/}"' zsh "${inside}")" \
      'the user aliases are not compiled into the file'
  } always {
    command rm -rf "${sandbox}"
  }
}
