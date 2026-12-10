ObjC.import('Foundation');
function run(argv) {
  var cal = $.NSCalendar.alloc.initWithCalendarIdentifier($.NSCalendarIdentifierChinese);
  cal.timeZone = $.NSTimeZone.timeZoneWithName('Asia/Shanghai');
  var greg = $.NSCalendar.alloc.initWithCalendarIdentifier($.NSCalendarIdentifierGregorian);
  greg.timeZone = $.NSTimeZone.timeZoneWithName('Asia/Shanghai');
  var out = [];
  var days = [[2026,12,8],[2027,2,6],[2030,2,2],[2030,2,3],[1987,7,26],[2018,11,7],[2018,11,8],[2057,9,28],[2097,8,7],[1954,2,3],[1999,1,17]];
  for (var i = 0; i < days.length; i++) {
    var c = $.NSDateComponents.alloc.init;
    c.year = days[i][0]; c.month = days[i][1]; c.day = days[i][2]; c.hour = 12;
    var d = greg.dateFromComponents(c);
    var units = $.NSCalendarUnitEra | $.NSCalendarUnitYear | $.NSCalendarUnitMonth | $.NSCalendarUnitDay;
    var lc = cal.componentsFromDate(units, d);
    out.push(days[i].join('-') + ' month ' + lc.month + (lc.isLeapMonth ? 'bis' : '') + ' day ' + lc.day + ' cyclicYear ' + lc.year + ' era ' + lc.era);
  }
  return out.join('\n');
}
