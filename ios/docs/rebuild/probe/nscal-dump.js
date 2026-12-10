ObjC.import('Foundation');
function pad(n) { return (n < 10 ? '0' : '') + n; }
function run(argv) {
  var cal = $.NSCalendar.alloc.initWithCalendarIdentifier($.NSCalendarIdentifierChinese);
  cal.timeZone = $.NSTimeZone.timeZoneWithName('Asia/Shanghai');
  var units = $.NSCalendarUnitYear | $.NSCalendarUnitMonth | $.NSCalendarUnitDay;
  var out = [];
  // Noon in Shanghai = 04:00 UTC: the same instant rules.js reads.
  var start = Date.UTC(1900, 0, 1) / 1000 + 4 * 3600;
  var end = Date.UTC(2100, 11, 31) / 1000 + 4 * 3600;
  for (var t = start; t <= end; t += 86400) {
    var d = $.NSDate.dateWithTimeIntervalSince1970(t);
    var lc = cal.componentsFromDate(units, d);
    var g = new Date((t - 4 * 3600) * 1000);
    out.push(g.getUTCFullYear() + '-' + pad(g.getUTCMonth() + 1) + '-' + pad(g.getUTCDate()) + ' ' + lc.month + (lc.isLeapMonth ? 'bis' : '') + ' ' + lc.day + ' ' + lc.year);
  }
  return out.join('\n');
}
