# Shell defaults from omakub-configs: environment, aliases, functions, prompt, tools.
# Remove this block to stop using them; what you add below always wins.
if [[ -f /usr/share/omakub-configs/bash/rc ]]; then
  source /usr/share/omakub-configs/bash/rc
fi

# Omabuntu shell additions: the omakub command and its completions.
if [[ -f ${OMAKUB_PATH:-$HOME/.local/share/omakub}/default/bash/rc ]]; then
  source "${OMAKUB_PATH:-$HOME/.local/share/omakub}/default/bash/rc"
fi

# Add your own exports, aliases, and functions here.
