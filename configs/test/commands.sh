#!/bin/bash
# HOME is set per test by run_tests, in the subshell that runs the test.
# shellcheck disable=SC2031

# Behaviour of the dotfiles commands and the environment generator, run on a
# staged tree with a temporary HOME for every case. Never touches the real home.

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname -- "$(readlink -f -- "$0")")/lib.sh"

product="${1:-omakub}"
root="$(stage_product "$product")"
bin="$root/usr/lib/$product/bin/$product"
generator="$root/usr/lib/systemd/user-environment-generators/60-$product-configs"
installed="/usr/share/$product-configs"

test_install_creates_missing_files() {
  "$bin-dotfiles-install" >/dev/null

  assert_file "$HOME/.config/alacritty/alacritty.toml"
  assert_contains "$HOME/.config/git/config" "$installed/base/git/config"
  assert_contains "$HOME/.bashrc" "$installed/bash/rc"
  assert_file "$HOME/.config/btop/btop.conf"
  assert_missing "$HOME/.config/starship.toml"
  assert_missing "$HOME/.config/fastfetch/config.jsonc"
}

test_install_keeps_personal_files() {
  mkdir -p "$HOME/.config/git"
  echo "[user] name = Me" >"$HOME/.config/git/config"
  echo "alias ll='ls -l'" >"$HOME/.bashrc"

  "$bin-dotfiles-install" >/dev/null

  assert_equals "$(cat "$HOME/.config/git/config")" "[user] name = Me"
  assert_equals "$(cat "$HOME/.bashrc")" "alias ll='ls -l'"
}

test_install_replaces_distro_bashrc_with_backup() {
  if [[ ! -f /etc/skel/.bashrc ]]; then
    skip "no /etc/skel/.bashrc"
    return
  fi
  cp /etc/skel/.bashrc "$HOME/.bashrc"

  "$bin-dotfiles-install" --only bash >/dev/null

  assert_contains "$HOME/.bashrc" "$installed/bash/rc"
  assert_equals "$(find "$HOME/.local/state/$product/backups" -name .bashrc | wc -l)" "1"
}

test_install_only_and_none() {
  "$bin-dotfiles-install" --only git,tmux >/dev/null

  assert_file "$HOME/.config/git/config"
  assert_file "$HOME/.config/tmux/tmux.conf"
  assert_missing "$HOME/.config/alacritty/alacritty.toml"

  rm -rf "${HOME:?}/.config"
  "$bin-dotfiles-install" --none >/dev/null
  assert_missing "$HOME/.config"
}

test_install_rejects_unknown_app() {
  assert_fails "$bin-dotfiles-install" --only nope
}

test_dry_run_writes_nothing() {
  "$bin-dotfiles-install" --dry-run >/dev/null
  "$bin-dotfiles-customize" starship --dry-run >/dev/null

  assert_equals "$(find "$HOME" -mindepth 1 | wc -l)" "0"
}

test_customize_takes_over_a_fallback() {
  "$bin-dotfiles-customize" starship >/dev/null

  assert_same "$HOME/.config/starship.toml" "$root$installed/base/starship/starship.toml"
  assert_status starship "own copy, same as the default"
}

test_customize_never_overwrites() {
  mkdir -p "$HOME/.config"
  echo "mine" >"$HOME/.config/starship.toml"

  "$bin-dotfiles-customize" starship >/dev/null

  assert_equals "$(cat "$HOME/.config/starship.toml")" "mine"
}

test_status_reports_each_state() {
  "$bin-dotfiles-install" --only alacritty,btop >/dev/null
  mkdir -p "$HOME/.config/kitty"
  echo "font_size 12" >"$HOME/.config/kitty/kitty.conf"
  echo "# changed" >>"$HOME/.config/btop/btop.conf"

  assert_status alacritty "includes the defaults"
  assert_status kitty "own file, defaults not included"
  assert_status btop "own file"
  assert_status starship "default in use"
  assert_status ghostty "not installed"
}

test_diff_shows_changes() {
  "$bin-dotfiles-install" --only git >/dev/null
  echo "[user] name = Me" >>"$HOME/.config/git/config"

  assert_output_contains "+[user] name = Me" "$bin-dotfiles-diff" git
}

test_reset_backs_up_and_restores() {
  mkdir -p "$HOME/.config/alacritty"
  echo "mine" >"$HOME/.config/alacritty/alacritty.toml"

  "$bin-dotfiles-reset" alacritty --yes >/dev/null

  assert_contains "$HOME/.config/alacritty/alacritty.toml" "$installed/base/alacritty/alacritty.toml"
  assert_equals "$(cat "$HOME"/.local/state/"$product"/backups/*/.config/alacritty/alacritty.toml)" "mine"
}

test_reset_returns_a_fallback_to_the_default() {
  mkdir -p "$HOME/.config"
  echo "mine" >"$HOME/.config/starship.toml"

  "$bin-dotfiles-reset" starship --yes >/dev/null

  assert_missing "$HOME/.config/starship.toml"
  assert_status starship "default in use"
}

test_reset_needs_confirmation_without_a_terminal() {
  mkdir -p "$HOME/.config"
  echo "mine" >"$HOME/.config/starship.toml"

  assert_fails "$bin-dotfiles-reset" starship </dev/null

  assert_equals "$(cat "$HOME/.config/starship.toml")" "mine"
}

test_generator_sets_fallback_only_without_user_file() {
  assert_output_contains "STARSHIP_CONFIG=$installed/base/starship/starship.toml" "$generator"

  mkdir -p "$HOME/.config"
  echo "mine" >"$HOME/.config/starship.toml"
  assert_output_lacks "STARSHIP_CONFIG" "$generator"
}

test_generator_prepends_xdg_dirs_once() {
  local output

  output="$(XDG_CONFIG_DIRS="$installed/xdg/config:/etc/xdg" "$generator")"

  assert_equals "$(grep '^XDG_CONFIG_DIRS=' <<<"$output")" "XDG_CONFIG_DIRS=$installed/xdg/config:/etc/xdg"
  assert_output_contains "XDG_DATA_DIRS=$installed/xdg/data:/usr/local/share:/usr/share" env -u XDG_DATA_DIRS "$generator"
}

test_generator_export_unsets_stale_fallback() {
  mkdir -p "$HOME/.config"
  echo "mine" >"$HOME/.config/starship.toml"

  assert_output_contains "unset STARSHIP_CONFIG" \
    env STARSHIP_CONFIG="$installed/base/starship/starship.toml" "$generator" --export
}

test_generator_survives_missing_home() {
  assert_equals "$(env -u HOME "$generator")" ""
}

test_bashrc_works_without_the_package() {
  "$bin-dotfiles-install" --only bash >/dev/null

  # The package is not installed here, so every guarded source must be skipped.
  assert_succeeds env -i HOME="$HOME" TERM=dumb bash -ic true
}

test_bash_layer_loads() {
  assert_succeeds env -i HOME="$HOME" TERM=dumb PATH=/usr/bin:/bin \
    bash -c "source '$root$installed/bash/rc' && alias .. >/dev/null"
}

run_tests "$product"
