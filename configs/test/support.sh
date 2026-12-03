#!/bin/bash
# The checks are called through check(), which shellcheck cannot follow
# (SC2329, or SC2317 before shellcheck 0.10).
# shellcheck disable=SC2317,SC2329

# Checks each mechanism of the apps table against the real apps, with the
# package installed: run inside a container by test/container.sh. Every check
# uses a fresh temporary HOME. Prints one line per check:
#   <app> | <mode> | <result> | <what was checked>
# where result is "verified", "fails" or "skipped: <reason>".

set -uo pipefail

product="${1:?usage: support.sh <omakub|omadeb>}"
installed="/usr/share/$product-configs"
starter="$installed/starter"
generator="/usr/lib/systemd/user-environment-generators/60-$product-configs"
failures=0

new_home() {
  HOME="$(mktemp -d)"
  export HOME
  unset XDG_CONFIG_HOME XDG_CONFIG_DIRS XDG_DATA_DIRS STARSHIP_CONFIG OPENCODE_CONFIG
  cd "$HOME" || exit 1
}

# Environment a session gets from the generator.
session_env() {
  local line

  while read -r line; do
    export "${line?}"
  done < <("$generator")
}

report() {
  local app="$1" mode="$2" result="$3" check="$4"

  echo "$app | $mode | $result | $check"
  if [[ $result == "fails" ]]; then
    failures=$((failures + 1))
  fi
}

check() {
  local app="$1" mode="$2" description="$3"
  shift 3

  if "$@" >/dev/null 2>&1; then
    report "$app" "$mode" verified "$description"
  else
    report "$app" "$mode" fails "$description"
  fi
}

needs() {
  local command
  for command in "$@"; do
    command -v "$command" >/dev/null || return 1
  done
}

install_starter() {
  mkdir -p "$(dirname -- "$HOME/$1")"
  cp "$starter/$1" "$HOME/$1"
}

# --- include -----------------------------------------------------------------

bash_include() {
  new_home
  install_starter .bashrc
  echo "alias ll='echo mine'" >>"$HOME/.bashrc"

  [[ $(TERM=dumb bash -ic 'alias ..; alias ll' 2>/dev/null) == *"cd .."*"echo mine"* ]]
}

git_include() {
  new_home
  install_starter .config/git/config
  printf '[pull]\n\trebase = false\n' >>"$HOME/.config/git/config"

  [[ $(git config diff.algorithm) == "histogram" && $(git config pull.rebase) == "false" ]]
}

git_include_missing() {
  new_home
  mkdir -p "$HOME/.config/git"
  printf '[include]\n\tpath = /nonexistent/config\n' >"$HOME/.config/git/config"

  git config -l
}

tmux_include() {
  new_home
  install_starter .config/tmux/tmux.conf
  echo "set -g history-limit 7" >>"$HOME/.config/tmux/tmux.conf"

  local values
  values="$(tmux -L "support$$" -f "$HOME/.config/tmux/tmux.conf" start-server \; show -gv prefix \; show -gv history-limit \; kill-server)"
  [[ $values == $'C-Space\n7' ]]
}

tmux_include_missing() {
  new_home
  echo "source-file -q /nonexistent/tmux.conf" >"$HOME/tmux.conf"

  tmux -L "missing$$" -f "$HOME/tmux.conf" start-server \; kill-server
}

kitty_include() {
  new_home
  install_starter .config/kitty/kitty.conf
  echo "font_size 13.0" >>"$HOME/.config/kitty/kitty.conf"

  local values
  values="$(kitty +runpy 'from kitty.config import load_config; import os; o = load_config(os.path.expanduser("~/.config/kitty/kitty.conf")); print(o.font_size, o.window_padding_width.top)')"
  [[ $values == "13.0 14.0" ]]
}

# The font chosen with <product>-font-set sits between the defaults and the theme.
kitty_font() {
  new_home
  install_starter .config/kitty/kitty.conf
  mkdir -p "$HOME/.local/state/$product/current/font"
  echo "font_family Test Mono" >"$HOME/.local/state/$product/current/font/kitty.conf"

  local family
  family="$(kitty +runpy 'from kitty.config import load_config; import os; o = load_config(os.path.expanduser("~/.config/kitty/kitty.conf")); print(o.font_family)')"
  [[ $family == *"Test Mono"* ]]
}

alacritty_include() {
  new_home
  install_starter .config/alacritty/alacritty.toml

  # migrate follows imports and fails on unknown keys or unreadable files.
  alacritty migrate --dry-run --config-file "$HOME/.config/alacritty/alacritty.toml"
}

xcompose_include() {
  grep -q '^include "%L"' "$installed/base/xcompose/XCompose" &&
    grep -q "^include \"$installed/base/xcompose/XCompose\"" "$starter/.XCompose"
}

# --- env -----------------------------------------------------------------------

starship_env() {
  new_home
  session_env

  [[ $STARSHIP_CONFIG == "$installed/base/starship/starship.toml" ]] &&
    [[ $(starship print-config directory.truncation_length 2>/dev/null) == *"2"* ]]
}

starship_env_user_file() {
  new_home
  mkdir -p "$HOME/.config"
  echo 'add_newline = false' >"$HOME/.config/starship.toml"
  session_env

  [[ -z ${STARSHIP_CONFIG:-} ]]
}

# --- xdg -----------------------------------------------------------------------

# fastfetch takes the home from passwd unless XDG_CONFIG_HOME is set.
fastfetch_xdg() {
  new_home
  session_env

  [[ $(XDG_CONFIG_HOME="$HOME/.config" fastfetch --pipe 2>/dev/null) == *"Hardware"* ]]
}

fastfetch_xdg_user_file() {
  new_home
  session_env
  mkdir -p "$HOME/.config/fastfetch"
  echo '{"modules": ["title"]}' >"$HOME/.config/fastfetch/config.jsonc"

  [[ $(XDG_CONFIG_HOME="$HOME/.config" fastfetch --pipe 2>/dev/null) != *"Hardware"* ]]
}

user_dirs_xdg() {
  new_home
  session_env
  LANG=C xdg-user-dirs-update

  # The file holds a literal $HOME.
  # shellcheck disable=SC2016
  grep -q '^XDG_DESKTOP_DIR="$HOME/."$' "$HOME/.config/user-dirs.dirs" &&
    grep -q '^XDG_DOWNLOAD_DIR="$HOME/Downloads"$' "$HOME/.config/user-dirs.dirs"
}

mimeapps_xdg() {
  new_home
  session_env

  [[ $(gio mime text/plain 2>/dev/null) == *": nvim.desktop"* ]]
}

mimeapps_xdg_user_wins() {
  new_home
  session_env
  mkdir -p "$HOME/.config"
  printf '[Default Applications]\ntext/plain=Alacritty.desktop;\n' >"$HOME/.config/mimeapps.list"

  [[ $(gio mime text/plain 2>/dev/null) == *": Alacritty.desktop"* ]]
}

desktop_entries_valid() {
  local entry

  for entry in "$installed"/xdg/data/applications/*.desktop; do
    if grep -q '^Hidden=true' "$entry"; then
      continue
    fi
    desktop-file-validate "$entry" | grep -q 'error:' && return 1
  done
  return 0
}

terminals_xdg() {
  new_home
  session_env

  [[ $(xdg-terminal-exec --print-id 2>/dev/null) == "Alacritty.desktop" ]]
}

# --- login shells and removal --------------------------------------------------

profile_login_shell() {
  new_home

  [[ $(sh -lc 'echo "$XDG_CONFIG_DIRS"') == "$installed/xdg/config:/etc/xdg" ]] &&
    [[ $(bash -lc 'echo "$XDG_DATA_DIRS"') == "$installed/xdg/data:"* ]]
}

run_checks() {
  check bash include "user lines after the include win" bash_include
  check git include "defaults apply, user lines after the include win" git_include
  check git include "missing include file is ignored" git_include_missing
  check tmux include "defaults apply, user lines after source-file win" tmux_include
  check tmux include "source-file -q ignores a missing file" tmux_include_missing

  if needs kitty; then
    check kitty include "defaults apply, user lines after the include win" kitty_include
    check kitty include "the font file from the state folder applies" kitty_font
  else
    report kitty include "skipped: not in the archive" "-"
  fi

  if needs alacritty && alacritty migrate --help >/dev/null 2>&1 && alacritty --version | grep -qE ' 0\.(1[4-9]|[2-9][0-9])'; then
    check alacritty include "thin file and imports parse (general.import needs 0.14+)" alacritty_include
  else
    report alacritty include "skipped: archive version older than 0.14" "-"
  fi

  check xcompose include "thin file includes the defaults, which include the locale" xcompose_include

  if needs starship; then
    check starship env "STARSHIP_CONFIG set while ~/.config/starship.toml is missing" starship_env
    check starship env "not set once the user has a file" starship_env_user_file
  else
    report starship env "skipped: not in the archive" "-"
  fi

  if needs fastfetch; then
    check fastfetch xdg "default found through XDG_CONFIG_DIRS" fastfetch_xdg
    check fastfetch xdg "user file wins" fastfetch_xdg_user_file
  else
    report fastfetch xdg "skipped: not in the archive" "-"
  fi

  check user-dirs xdg "user-dirs.defaults read from XDG_CONFIG_DIRS" user_dirs_xdg
  check mimeapps xdg "default applications from XDG_CONFIG_DIRS" mimeapps_xdg
  check mimeapps xdg "user mimeapps.list wins" mimeapps_xdg_user_wins
  check desktop-entries xdg "desktop entries validate" desktop_entries_valid

  if xdg-terminal-exec --help 2>&1 | grep -q -- '--print-id'; then
    check xdg-terminals xdg "xdg-terminal-exec picks Alacritty" terminals_xdg
  else
    report xdg-terminals xdg "skipped: this xdg-terminal-exec has no --print-id or needs a display" "-"
  fi

  check profile.d env "login shells get the XDG layer" profile_login_shell
}

run_checks
exit $((failures > 0))
