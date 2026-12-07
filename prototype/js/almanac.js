// Deterministic, on-device calendar math. No ephemeris, no network.

export const BRANCHES = ['Rat', 'Ox', 'Tiger', 'Rabbit', 'Dragon', 'Snake', 'Horse', 'Goat', 'Monkey', 'Rooster', 'Dog', 'Pig'];

// Lunar New Year (month, day) per Gregorian year. A birth before this date
// belongs to the previous zodiac year. PROTOTYPE: covers 1980-2010 only;
// the shipping app needs the full 1930-2015 table.
const LNY = {
  1980: [2, 16], 1981: [2, 5], 1982: [1, 25], 1983: [2, 13], 1984: [2, 2], 1985: [2, 20],
  1986: [2, 9], 1987: [1, 29], 1988: [2, 17], 1989: [2, 6], 1990: [1, 27], 1991: [2, 15],
  1992: [2, 4], 1993: [1, 23], 1994: [2, 10], 1995: [1, 31], 1996: [2, 19], 1997: [2, 7],
  1998: [1, 28], 1999: [2, 16], 2000: [2, 5], 2001: [1, 24], 2002: [2, 12], 2003: [2, 1],
  2004: [1, 22], 2005: [2, 9], 2006: [1, 29], 2007: [2, 18], 2008: [2, 7], 2009: [1, 26],
  2010: [2, 14]
};

export function parseDate(iso) {
  const [y, m, d] = iso.split('-').map(Number);
  return new Date(y, m - 1, d);
}

export function natalBranch(date) {
  let y = date.getFullYear();
  const [lm, ld] = LNY[y] || [2, 4];
  const m = date.getMonth() + 1;
  if (m < lm || (m === lm && date.getDate() < ld)) y -= 1;
  return ((y - 4) % 12 + 12) % 12;
}

export function jdn(date) {
  const y = date.getFullYear(), m = date.getMonth() + 1, d = date.getDate();
  const a = Math.floor((14 - m) / 12), y2 = y + 4800 - a, m2 = m + 12 * a - 3;
  return d + Math.floor((153 * m2 + 2) / 5) + 365 * y2 + Math.floor(y2 / 4) - Math.floor(y2 / 100) + Math.floor(y2 / 400) - 32045;
}

// Earthly branch of the day (sexagenary day cycle). Checked against two known
// days: 2000-01-01 is a Horse day, 2024-02-10 is a Dragon day.
export function dayBranch(date) {
  return ((jdn(date) - 11) % 12 + 12) % 12;
}

// Lunar mansion of the day: a 28-day cycle locked to the weekday (Horn always
// falls on a Thursday). PROTOTYPE: the weekday lock is right, but which of the
// four possible phases is correct has NOT been verified against an almanac.
export function dayMansion(date) {
  return ((jdn(date) + 11) % 28 + 28) % 28;
}

// Relation of the day's branch (d) to the natal branch (n).
export function relation(n, d) {
  const diff = ((d - n) % 12 + 12) % 12;
  if (diff === 0) return 'same';
  if (diff === 6) return 'clash';
  if ((n + d) % 12 === 1) return 'accord';
  if (diff === 4 || diff === 8) return 'trine';
  if ((n + d) % 12 === 7) return 'harm';
  return 'still';
}

const DOW = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
const MON = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

export function fmtDate(date) {
  return `${DOW[date.getDay()]} ${String(date.getDate()).padStart(2, '0')} ${MON[date.getMonth()]} ${date.getFullYear()}`;
}

export function fmtShort(date) {
  return `${String(date.getDate()).padStart(2, '0')} ${MON[date.getMonth()]}`;
}
