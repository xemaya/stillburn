# iOS rebuild: design (2026-12-10)

The native SwiftUI app is rebuilt to do what the web prototype in `web/` does. This folder holds the design that
every iOS work stream follows.

- `architecture.md`: the plan. Its header gives the order of authority when documents disagree.
- `streams/`: the brief of each of the five parallel streams (A–E), and the rules they share.
- `s0-report.md`: what the skeleton (S0) built, its departures from the plan, what each stream must know, and the
  review fixes. For the declarations of the plan's §3, the S0 code is authoritative.
- `open-questions.md` (in Chinese): the decisions only the product owner can make, each with the default used until
  it is made.
- `map-*.md`: six maps written from branch `move-star` at `10ea427`: the web flow (front and back halves), the rules
  and words, the server contract, the look, and the requirements beyond the web.
- `design-*.md`: the three candidate designs the architecture was chosen from, kept for their reasoning.
- Prototypes, probes and fixtures that the documents cite: `proto-script/`, `swift/`, `tools-proposal/`,
  `fixtures-preview/`, `contract-fixtures/`, `jsc-probe/`, `ref-src/`, `fontcheck/`, `.work-flow-back/`, `probe*/`,
  `_verify62/`. Build products are not kept, and `probe/` leaves out its raw calendar dumps over 1 MB.
- `ref/`: the web reference renders. The JSON geometry beside each render and `ref/assets/` are in git. The PNGs
  (about 90 MB) are not: `ref-src/shoot.mjs` renders them again with headless Chrome against a local copy of the web.

The documents were written in a scratch folder and moved here. "This folder" in them means `ios/docs/rebuild/`, and
the paths they give are relative to it.

Hosts, keys, provider names and deploy details never appear here: the repository is public. The documents use
placeholders such as `<API_BASE_URL>`.
