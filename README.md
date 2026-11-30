# packages

Omakasui's own packages for Omabuntu and Omadeb, one per folder. Each source builds one binary package per product (`omakub-X`, `omadeb-X`), published through apt-omakasui. Third-party software lives in apt-packages.

| Folder | Packages | What it is |
| --- | --- | --- |
| [`configs/`](configs/) | `omakub-configs`, `omadeb-configs` | Default configuration, the bash layer, the XDG layer and the `dotfiles` commands |

Rules every package follows: [PACKAGING.md](PACKAGING.md).

## Build and test

```bash
tools/lint configs                      # packaging rules
configs/test/run.sh                     # unit tests, no extra software
configs/test/container.sh trixie        # build, install and check against the real apps
docker build --build-arg BASE_IMAGE=ubuntu:24.04 --build-arg SUITE=noble \
  --output type=local,dest=out configs  # .deb files for one suite
```

CI runs the same steps for every changed package, on noble, resolute and trixie.

## History

`configs/` keeps the history of omadots, which it replaces.
