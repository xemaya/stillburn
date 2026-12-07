#!/bin/sh
# Check the pages' source, then run StillburnKit's unit tests.
# With full Xcode selected, plain `swift test` is enough. With only the Command
# Line Tools, the Testing framework is not on the default search path, so this
# script points the compiler and linker at it.
set -e
# The mechanical half of docs/design/screen-checker.md comes first.
python3 "$(dirname "$0")/check-screens.py"
cd "$(dirname "$0")/StillburnKit"
CLT=/Library/Developer/CommandLineTools/Library/Developer
if xcode-select -p | grep -q CommandLineTools && [ -d "$CLT/Frameworks/Testing.framework" ]; then
  exec swift test -Xswiftc -F -Xswiftc "$CLT/Frameworks" -Xlinker -F -Xlinker "$CLT/Frameworks" \
    -Xlinker -rpath -Xlinker "$CLT/Frameworks" -Xlinker -rpath -Xlinker "$CLT/usr/lib" "$@"
fi
exec swift test "$@"
