#!/usr/bin/env zsh
(( ${+functions[assert_eq]} )) || source "${0:h:h}/lib/harness.zsh"
: "${_ZPM_DIR:=${0:A:h:h:h}}"
fpath=("${_ZPM_DIR}/functions" $fpath)
autoload -Uz @zpm-get-plugin-name @zpm-get-plugin-path @zpm-get-plugin-basename \
  @zpm-get-plugin-functions-path @zpm-get-plugin-bin-path @zpm-get-plugin-file-path \
  @zpm-get-plugin-autoload

# With -r a getter leaves its result in REPLY and prints nothing, so callers need no subshell.
() {
  local root="$1" REPLY
  local out="${root}/out"
  local _ZPM_PLUGINS_DIR="${root}/plugins"
  local dir="${root}/a\\tb"
  mkdir -p "${dir}/functions" "${dir}/bin" "${root}/completions" "${root}/empty"
  : >| "${dir}/foo.zsh"
  : >| "${root}/completions/_foo"

  _check_reply() {
    local expected="$1" msg="$2"
    shift 2
    REPLY=stale
    "$@" >| "$out"
    assert_eq "$expected" "$REPLY" "${msg}: REPLY"
    assert_eq '' "$(<$out)" "${msg}: prints nothing"
  }

  _check_reply 'user/repo' 'name -r' @zpm-get-plugin-name -r 'user/repo,async'
  _check_reply 'repo' 'basename -r' @zpm-get-plugin-basename -r 'user/repo'
  _check_reply "${root}/plugins/user---repo" 'path -r' @zpm-get-plugin-path -r 'user/repo'
  _check_reply "${_ZPM_DIR}" 'path -r @zpm' @zpm-get-plugin-path -r '@zpm'
  _check_reply "${dir:a}/functions" 'functions-path -r' @zpm-get-plugin-functions-path -r 'u/foo' "$dir"
  _check_reply "${root:a}/completions"$'\n''_*' 'functions-path -r, completions only' \
    @zpm-get-plugin-functions-path -r 'u/foo' "${root}/completions"
  _check_reply '' 'functions-path -r, none' @zpm-get-plugin-functions-path -r 'u/foo' "${root}/empty"
  _check_reply "${dir:a}/bin" 'bin-path -r' @zpm-get-plugin-bin-path -r 'u/foo' "$dir"
  _check_reply '' 'bin-path -r, none' @zpm-get-plugin-bin-path -r 'u/foo' "${root}/empty"
  _check_reply "${dir}/foo.zsh" 'file-path -r' @zpm-get-plugin-file-path -r 'u/foo' "$dir" 'foo'
  _check_reply '' 'file-path -r, none' @zpm-get-plugin-file-path -r 'u/foo' "${root}/empty" 'foo'
  _check_reply 'f1:f2' 'autoload -r' @zpm-get-plugin-autoload -r 'u/foo,autoload:f2' 'f1'
  assert_fail @zpm-get-plugin-file-path -r 'u/foo' "${root}/empty" 'foo' 'file-path -r fails without a file'

  unfunction _check_reply
  command rm -rf "$root"
} "$(mktemp -d)"
