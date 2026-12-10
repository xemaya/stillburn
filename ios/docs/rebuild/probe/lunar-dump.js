// Same code runs in node and in jsc: one line per civil day, "YYYY-MM-DD month day relatedYear yearName".
var out = typeof print === 'function' && typeof process === 'undefined' ? print : (s) => lines.push(s);
var lines = [];
var f = new Intl.DateTimeFormat('en-u-ca-chinese', { timeZone: 'Asia/Shanghai', year: 'numeric', month: 'numeric', day: 'numeric' });
var g = new Intl.DateTimeFormat('en-u-ca-chinese', { timeZone: 'Asia/Shanghai', dateStyle: 'full' });
var start = Date.UTC(1900, 0, 1), end = Date.UTC(2100, 11, 31);
for (var t = start; t <= end; t += 86400000) {
  var at = new Date(t + 4 * 3600000);
  var p = f.formatToParts(at), q = g.formatToParts(at);
  var get = function (ps, ty) { for (var i = 0; i < ps.length; i++) if (ps[i].type === ty) return ps[i].value; return '?'; };
  var d = new Date(t);
  var key = d.getUTCFullYear() + '-' + String(d.getUTCMonth() + 1).padStart(2, '0') + '-' + String(d.getUTCDate()).padStart(2, '0');
  out(key + ' ' + get(p, 'month') + ' ' + get(p, 'day') + ' ' + get(p, 'relatedYear') + ' ' + get(q, 'yearName'));
}
if (typeof process !== 'undefined') process.stdout.write(lines.join('\n') + '\n');
