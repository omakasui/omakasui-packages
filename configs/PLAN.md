# configs plan

Status of the package against the 2.0 plan (phase A), and what is left for the next phases. Decisions and reasoning live in the Omabuntu/Omadeb 2.0 technical sheet; the rules in [PACKAGING.md](../PACKAGING.md).

## Done in phase A

- History of omadots imported under `configs/` (`git log --follow` works); omadots' tool, personal configs and `boot.sh` removed.
- Defaults from `omabuntu/config` and `omadeb/config`, split into `share/common` and per-product folders.
- Bash layer: omadots helpers merged with the generic parts of `omabuntu/default/bash`, every source guarded, `set +h` dropped.
- XDG layer: desktop entries, `mimeapps.list` in place of about 40 `xdg-mime` calls, `user-dirs.defaults`, `xdg-terminals.list`, XCompose as a thin include.
- `dotfiles install|customize|status|diff|reset`, environment generator and profile.d snippet.
- Tests: structure and commands (temporary HOME), support checks in noble, resolute and trixie containers, removal check.

## Changes from the technical sheet

- `zellij` is a copy, not an include: `restart-zellij` touches the file in home to reload the theme, and the theme is read from `~/.config/zellij/themes/current.kdl`. No wasm plugins are shipped: the old zellij config uses built-in plugins only.
- `ghostty` is a copy: `config-file` is loaded after the file that names it, so the default would override the user.
- Files map to each product through `stage` rather than `.install` files, because commands are renamed per product.

## Open, to check on a GNOME VM (phase B)

- [ ] `XDG_DATA_DIRS` and `XDG_CONFIG_DIRS` from profile.d survive into the GNOME session on noble, resolute and trixie (gdm sets `XDG_DATA_DIRS` from the session's `DesktopNames`).
- [ ] Hidden desktop entries (`Hidden=true` in `xdg/data`) disappear from the GNOME app grid.
- [ ] `xdg-terminal-exec` picks Alacritty from `xdg-terminals.list`: not testable headless.
- [ ] `user-dirs.defaults` with `DESKTOP=.`: GLib returns `$HOME/.`; check Nautilus and the desktop icons extension on Ubuntu.
- [ ] Alacritty 0.14 or later on noble comes from apt-packages: `general.import` needs it.

## Phase B (integration)

Done in Omabuntu (branch `2.0`):

- The installer installs `<product>-configs` and asks whether the user manages dotfiles already: all, `--only` or `--none` (`OMAKUB_DOTFILES` skips the question).
- `refresh-config` and `reinstall-configs` reset the apps of this package through `dotfiles reset`; the product keeps only the configs this package does not cover.
- `theme-set` writes `~/.local/state/<product>/current/` and links `~/.config/btop/themes/current.theme` and `~/.config/zellij/themes/current.kdl`.
- `font-set` and `font-size-set` write `~/.local/state/<product>/current/font/`, imported by the starters and the ghostty default; `env-set` writes `~/.config/environment.d/90-<product>-env.conf`.
- The product's `default/bash/rc` holds only product additions: the session fallback, `gum.env`, the dispatcher's completions, the transcoding helpers.

Left:

- `upgrade-to-2` converts 1.x homes: a file equal to a historic default becomes thin or goes back to the fallback; otherwise only the include line is added.
- `omakub-zellij` is removed by the upgrade; its setup command is replaced by `dotfiles customize zellij` and a product toggle for zellij as the Alacritty shell.
- The support table in README.md gains the kitty font row at the next `test/container.sh --write-readme`.

## Retiring the old repos

See [PACKAGING.md](../PACKAGING.md), "Bringing a package in".

- [x] `omadots`: moving, README notice and description since 2026-12-01.
- [ ] `omadots`: archived (nothing installs it; `omakasui.org/omadots` still serves its `boot.sh`).
- [ ] `omakasui-zellij`: moving at 2.0-rc, archived when the 1.x archive stops publishing `omakub-zellij`.
