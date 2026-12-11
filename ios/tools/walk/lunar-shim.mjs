// The lunar shim (R14; architecture.md 5.3 step 3). Node's ICU and Apple's disagree on hundreds of lunar dates (the
// 2027 new year among them), so a golden made with Node's would hold a lot and kinds the app never computes. Installed
// before any web or server module loads: a Chinese-calendar Intl.DateTimeFormat answers formatToParts from the month
// table the app ships (Tests/StillburnRulesTests/Fixtures/calendar.json, the JavaScriptCore table). Every other use
// of Intl is the real one.

import { readFileSync } from 'node:fs';

export function installLunarShim(calendarPath) {
  const cal = JSON.parse(readFileSync(calendarPath, 'utf8'));
  const [fy, fm, fd] = cal.from.split('-').map(Number);
  const from = Date.UTC(fy, fm - 1, fd);
  const rows = cal.months;
  const zero = new Set(cal.rawDayZero || []);
  const Real = Intl.DateTimeFormat;

  /** The row holding day index `i` (days since `from`), by binary search. */
  const rowOf = (i) => {
    let lo = 0;
    let hi = rows.length - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (rows[mid][0] <= i) lo = mid;
      else hi = mid - 1;
    }
    return rows[lo];
  };

  const chinese = (locales, options) => {
    const loc = [].concat(locales || []).join(',');
    return /-u-(?:.*-)?ca-chinese\b/.test(loc) || options?.calendar === 'chinese';
  };

  function Lunar(locales, options = {}) {
    const zone = options.timeZone || 'UTC';
    const civil = new Real('en-US', { timeZone: zone, year: 'numeric', month: 'numeric', day: 'numeric' });
    const formatToParts = (date) => {
      const p = Object.fromEntries(civil.formatToParts(date).map((x) => [x.type, x.value]));
      const key = `${p.year}-${String(p.month).padStart(2, '0')}-${String(p.day).padStart(2, '0')}`;
      const i = Math.round((Date.UTC(Number(p.year), Number(p.month) - 1, Number(p.day)) - from) / 86400000);
      if (i < 0 || i >= cal.count) throw new RangeError(`lunar shim: ${key} is outside ${cal.from}..${cal.to}`);
      const [first, year, month] = rowOf(i);
      const day = zero.has(key) ? 0 : i - first + 1;
      return [
        { type: 'month', value: String(month) }, { type: 'literal', value: '/' },
        { type: 'day', value: String(day) }, { type: 'literal', value: '/' },
        { type: 'relatedYear', value: String(year) },
      ];
    };
    return {
      formatToParts,
      format: (date) => formatToParts(date).map((x) => x.value).join(''),
      resolvedOptions: () => ({ locale: 'en-u-ca-chinese', calendar: 'chinese', numberingSystem: 'latn', timeZone: zone }),
    };
  }

  function DateTimeFormat(locales, options) {
    if (chinese(locales, options)) return Lunar(locales, options);
    return new Real(locales, options);
  }
  DateTimeFormat.prototype = Real.prototype;
  DateTimeFormat.supportedLocalesOf = Real.supportedLocalesOf;
  Intl.DateTimeFormat = DateTimeFormat;
}
