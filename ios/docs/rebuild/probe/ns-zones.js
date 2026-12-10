ObjC.import('Foundation');
function run() { var a = $.NSTimeZone.knownTimeZoneNames; var out = []; for (var i = 0; i < a.count; i++) out.push(ObjC.unwrap(a.objectAtIndex(i))); return JSON.stringify(out); }
