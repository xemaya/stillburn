// StillburnDesk (D; architecture.md 8.2): the app on the Mac, for looking and clicking, DEBUG only.
//
//   swift run StillburnDesk               the flow live in a phone-sized window, by mouse, with the debug panel
//                                         (long press the top-left corner): the S0 world (no server, a fresh phone)
//   swift run StillburnDesk --walk S01    a walk replayed headless, its moments shown one by one (arrow keys)
//   swift run StillburnDesk --check       the window's wiring, headless: one frame rendered, then exit
//   swift run StillburnDesk --walk F02 --check   the walk replayed headless: its moments counted, its outcome said
//   options: --size pro|se|max
//
// The Release build holds no DEBUG code: `ios/test.sh --release-check` builds this product with `-c release` and fails
// if `nm` finds TimeTravel in it.

import Foundation

#if DEBUG
Desk.run(CommandLine.arguments)
#else
FileHandle.standardError.write(Data("StillburnDesk: DEBUG builds only\n".utf8))
exit(1)
#endif
