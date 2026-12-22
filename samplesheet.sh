#!/bin/bash
# Purpose: Forward to bash/samplesheet.sh, for scripts that still use the old location
exec bash "$(dirname "${BASH_SOURCE[0]}")/bash/samplesheet.sh" "$@"
