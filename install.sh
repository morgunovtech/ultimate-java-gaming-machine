#!/bin/bash
# Installs the games setup on the connected phone; scripts/games.sh says what the options do.
exec "$(dirname "$0")/scripts/games.sh" install "$@"
