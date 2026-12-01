# packages

Omakasui's own packages, designed for the ecosystem.

| Folder | Packages | What it is |
| --- | --- | --- |
| [`configs/`](configs/) | `omakub-configs`, `omadeb-configs` | Default configuration, the bash layer, the XDG layer and the `dotfiles` commands |
| [`base/`](base/) | `omakub`, `omadeb`, `omakub-base`, `omadeb-base` | Metapackages, the core tools and system settings as drop-ins |
| [`docker/`](docker/) | `omakub-docker`, `omadeb-docker` | Docker daemon settings |
| [`gnome/`](gnome/) | `omakub-gnome`, `omadeb-gnome` | Desktop module (provisional: dependencies only) |
| [`gdm/`](gdm/) | `omakub-gdm`, `omadeb-gdm` | Login module (provisional: dependencies only) |
| [`plymouth/`](plymouth/) | `omakub-plymouth`, `omadeb-plymouth` | Boot module (provisional: dependencies only) |

Rules every package follows: [PACKAGING.md](PACKAGING.md).

## Build and test

```bash
tools/lint configs                      # packaging rules
configs/test/run.sh                     # unit tests, no extra software
configs/test/container.sh trixie        # build, install and check against the real apps
docker build --build-arg BASE_IMAGE=ubuntu:24.04 --build-arg SUITE=noble \
  --output type=local,dest=out configs  # .deb files for one suite
tools/check-deps noble out/*.deb        # every Depends and Recommends resolves on the suite
```

CI runs the same steps for every changed package, on noble, resolute and trixie.

