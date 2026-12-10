const d = new Date(Date.UTC(2026, 11, 10, 2, 5));
const s = d.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
print(JSON.stringify(s), [...s].map(c => c.codePointAt(0).toString(16)).join(' '));
print(JSON.stringify(new Intl.DateTimeFormat().resolvedOptions()));
print(JSON.stringify([1234.5].toLocaleString()), JSON.stringify((1234.5).toLocaleString()));
print("I".toLowerCase(), "ΣΑΣ".toLowerCase(), "İ".toLowerCase().length);
print(/\w+/.exec("café")[0], /\s/.test("\u0085"), /\s/.test("﻿"));
