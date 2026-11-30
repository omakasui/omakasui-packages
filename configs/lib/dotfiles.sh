# shellcheck shell=bash
# Shared code for the <product>-dotfiles-* commands. Sourced, never executed.
#
# The product comes from the command name (omakub-dotfiles-status -> omakub),
# so the same file serves omakub-configs and omadeb-configs. Data is read
# relative to the command, which lets the tests run on a staged tree; the
# installed path is only used to recognise includes in the user's files.

DRY_RUN=false
ASSUME_YES=false
BACKUP_DIR=""

declare -a APP_NAMES=()
declare -A APP_MODE=()
declare -A APP_PATH=()
declare -A APP_DEFAULT=()

dotfiles_init() {
  local command_path="$1"
  local command_name="${command_path##*/}"
  local bin_dir

  PRODUCT="${command_name%%-*}"
  bin_dir="$(dirname -- "$(readlink -f -- "$command_path")")"
  DATA_DIR="$(readlink -m -- "$bin_dir/../../../share/$PRODUCT-configs")"
  INSTALLED_DIR="/usr/share/$PRODUCT-configs"
  STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$PRODUCT"

  if [[ ! -f $DATA_DIR/apps ]]; then
    echo "Error: $PRODUCT-configs data not found in $DATA_DIR" >&2
    exit 1
  fi

  load_apps
}

load_apps() {
  local name mode path default

  # The fifth column, the variable of env apps, is read by the generator.
  while read -r name mode path default _; do
    if [[ -z $name || $name == \#* ]]; then
      continue
    fi

    APP_NAMES+=("$name")
    APP_MODE[$name]="$mode"
    APP_PATH[$name]="$path"
    APP_DEFAULT[$name]="$default"
  done <"$DATA_DIR/apps"
}

# Paths under .config/ follow XDG_CONFIG_HOME; the rest are relative to HOME.
home_file() {
  local path="${APP_PATH[$1]}"

  if [[ $path == .config/* ]]; then
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/${path#.config/}"
  else
    echo "$HOME/$path"
  fi
}

default_file() {
  echo "$DATA_DIR/${APP_DEFAULT[$1]}"
}

installed_default_file() {
  echo "$INSTALLED_DIR/${APP_DEFAULT[$1]}"
}

starter_file() {
  echo "$DATA_DIR/starter/${APP_PATH[$1]}"
}

# The file each mode puts in home: the thin starter for include, the default otherwise.
home_source_file() {
  if [[ ${APP_MODE[$1]} == "include" ]]; then
    starter_file "$1"
  else
    default_file "$1"
  fi
}

require_app() {
  local name="$1"

  if [[ -z $name ]]; then
    echo "Error: missing app name. Apps: ${APP_NAMES[*]}" >&2
    exit 2
  fi

  if [[ -z ${APP_MODE[$name]:-} ]]; then
    echo "Error: unknown app '$name'. Apps: ${APP_NAMES[*]}" >&2
    exit 2
  fi
}

# A ~/.bashrc identical to the one useradd copied from /etc/skel is not personal.
is_distro_bashrc() {
  local name="$1"
  local target

  target="$(home_file "$name")"

  [[ $name == "bash" && -f /etc/skel/.bashrc && -f $target ]] && cmp -s "$target" /etc/skel/.bashrc
}

includes_default() {
  local name="$1"

  grep -qF -- "$(installed_default_file "$name")" "$(home_file "$name")"
}

app_status() {
  local name="$1"
  local mode="${APP_MODE[$name]}"
  local target

  target="$(home_file "$name")"

  if [[ ! -e $target ]]; then
    case $mode in
      xdg | env) echo "default in use" ;;
      *) echo "not installed" ;;
    esac
    return
  fi

  case $mode in
    include)
      if is_distro_bashrc "$name"; then
        echo "distro file, install replaces it"
      elif includes_default "$name"; then
        echo "includes the defaults"
      else
        echo "own file, defaults not included"
      fi
      ;;
    *)
      if cmp -s "$target" "$(default_file "$name")"; then
        echo "own copy, same as the default"
      else
        echo "own file"
      fi
      ;;
  esac
}

# --- Actions, all honouring --dry-run ---------------------------------------

run() {
  if [[ $DRY_RUN == true ]]; then
    echo "  would run: $*"
  else
    "$@"
  fi
}

backup_file() {
  local file="$1"
  local relative="${file#"$HOME"/}"

  if [[ -z $BACKUP_DIR ]]; then
    BACKUP_DIR="$STATE_DIR/backups/dotfiles-$(date +%Y%m%d-%H%M%S)"
  fi

  echo "  backup: $BACKUP_DIR/$relative"
  run mkdir -p "$(dirname -- "$BACKUP_DIR/$relative")"
  run cp -a -- "$file" "$BACKUP_DIR/$relative"
}

write_from() {
  local source="$1"
  local target="$2"

  run mkdir -p "$(dirname -- "$target")"
  run cp -- "$source" "$target"
}

confirm() {
  local question="$1"
  local answer

  if [[ $ASSUME_YES == true || $DRY_RUN == true ]]; then
    return 0
  fi

  if [[ ! -t 0 ]]; then
    echo "Error: not a terminal; pass --yes to confirm." >&2
    exit 1
  fi

  read -r -p "$question [y/N] " answer
  [[ $answer == [yY]* ]]
}

# Creates what the app needs in home without touching a file the user owns.
install_app() {
  local name="$1"
  local mode="${APP_MODE[$name]}"
  local target

  target="$(home_file "$name")"

  case $mode in
    xdg | env)
      echo "$name: default in use without a file in home"
      ;;
    include | copy)
      if [[ ! -e $target ]]; then
        echo "$name: creating $target"
        write_from "$(home_source_file "$name")" "$target"
      elif is_distro_bashrc "$name"; then
        echo "$name: replacing the distro $target"
        backup_file "$target"
        write_from "$(home_source_file "$name")" "$target"
      else
        echo "$name: keeping your $target"
      fi
      ;;
  esac
}

# Hands a default over to the user: a copy for fallbacks, the thin file for includes.
customize_app() {
  local name="$1"
  local target

  target="$(home_file "$name")"

  if [[ -e $target ]]; then
    echo "$name: $target is already yours; edit it there."
    return
  fi

  echo "$name: creating $target"
  write_from "$(home_source_file "$name")" "$target"

  if [[ ${APP_MODE[$name]} == "env" || ${APP_MODE[$name]} == "xdg" ]]; then
    echo "$name: the default no longer applies; open a new session for env changes."
  fi
}

reset_app() {
  local name="$1"
  local mode="${APP_MODE[$name]}"
  local target

  target="$(home_file "$name")"

  if [[ -e $target ]]; then
    backup_file "$target"
  fi

  case $mode in
    xdg | env)
      if [[ -e $target ]]; then
        echo "$name: removing $target, the default applies again"
        run rm -f -- "$target"
      else
        echo "$name: already on the default"
      fi
      ;;
    include | copy)
      echo "$name: writing $target from the default"
      write_from "$(home_source_file "$name")" "$target"
      ;;
  esac
}

diff_app() {
  local name="$1"
  local target

  target="$(home_file "$name")"

  if [[ ! -e $target ]]; then
    echo "$name: no file in home ($(app_status "$name"))"
    return 0
  fi

  diff -u --label "default" --label "$target" "$(home_source_file "$name")" "$target"
}
