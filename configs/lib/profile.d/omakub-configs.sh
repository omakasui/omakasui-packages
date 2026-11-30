# Login shells: same environment as the systemd generator, which /etc/profile
# would otherwise override. A no-op once the package is removed.
_configs_generator=/usr/lib/systemd/user-environment-generators/60-omakub-configs
if [ -x "$_configs_generator" ]; then
  eval "$("$_configs_generator" --export)"
fi
unset _configs_generator
