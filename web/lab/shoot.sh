#!/bin/zsh
# Contact sheet of one guardian's appearing: ./shoot.sh <key> <outdir> [times...]  (see shoot.mjs)
exec node "${0:A:h}/shoot.mjs" "$@"
