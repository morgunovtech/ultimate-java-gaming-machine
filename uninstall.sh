#!/bin/bash
# Takes the games setup off the connected phone and puts the previous settings back.
exec "$(dirname "$0")/scripts/games.sh" uninstall
