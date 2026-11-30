#!/bin/bash
# Shape of the source tree: no overlap between common and product files, the
# two products differ only by name, and every row of the apps table points at
# files that exist in both staged packages.

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname -- "$(readlink -f -- "$0")")/lib.sh"

omakub_root="$(stage_product omakub)"
omadeb_root="$(stage_product omadeb)"

test_stage_rejects_a_file_in_common_and_product() {
  local copy="$work_dir/conflict"

  cp -a "$package_dir" "$copy"
  mkdir -p "$copy/share/omakub/base/git"
  cp "$copy/share/common/base/git/config" "$copy/share/omakub/base/git/config"

  assert_fails "$copy/stage" omakub "$work_dir/conflict-root"
}

# share/omadeb must be share/omakub with the product names swapped.
test_products_differ_only_by_name() {
  local file relative

  while read -r file; do
    relative="${file#"$package_dir/share/omakub/"}"
    relative="${relative//omakub/omadeb}"

    assert_file "$package_dir/share/omadeb/$relative"
    sed -e 's/omakub/omadeb/g; s/OMAKUB/OMADEB/g; s/Omabuntu/Omadeb/g' "$file" >"$work_dir/expected"
    diff -u "$work_dir/expected" "$package_dir/share/omadeb/$relative" >&2 || fail "share/omadeb/$relative drifted"
  done < <(find "$package_dir/share/omakub" -type f)

  assert_equals "$(find "$package_dir/share/omakub" -type f | wc -l)" "$(find "$package_dir/share/omadeb" -type f | wc -l)"
}

test_apps_table_matches_the_files() {
  local root product name mode path default variable share

  for root in "$omakub_root" "$omadeb_root"; do
    product="$(basename "$(find "$root/usr/share" -mindepth 1 -maxdepth 1 -name '*-configs')")"
    share="$root/usr/share/$product"

    while read -r name mode path default variable; do
      if [[ -z $name || $name == \#* ]]; then
        continue
      fi

      assert_file "$share/$default"

      case $mode in
        include)
          assert_contains "$share/starter/$path" "/usr/share/$product/$default"
          ;;
        env)
          [[ -n $variable ]] || fail "$name: env mode without a variable"
          ;;
        xdg)
          [[ $default == "xdg/config/${path#.config/}" ]] || fail "$name: xdg default must mirror $path"
          ;;
        copy) ;;
        *)
          fail "$name: unknown mode $mode"
          ;;
      esac
    done <"$share/apps"
  done
}

test_no_organisation_name_is_installed() {
  assert_equals "$(grep -rli omakasui "$omakub_root" "$omadeb_root" | wc -l)" "0"
  assert_equals "$(find "$omakub_root" "$omadeb_root" -iname '*omakasui*' | wc -l)" "0"
}

run_tests structure
