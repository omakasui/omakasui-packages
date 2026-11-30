# Shell defaults from omadeb-configs: environment, aliases, functions, prompt, tools.
# Remove this block to stop using them; what you add below always wins.
if [[ -f /usr/share/omadeb-configs/bash/rc ]]; then
  source /usr/share/omadeb-configs/bash/rc
fi

# Omadeb shell additions: the omadeb command and its completions.
if [[ -f ${OMADEB_PATH:-$HOME/.local/share/omadeb}/default/bash/rc ]]; then
  source "${OMADEB_PATH:-$HOME/.local/share/omadeb}/default/bash/rc"
fi

# Add your own exports, aliases, and functions here.
