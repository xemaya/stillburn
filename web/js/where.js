// Where she is, so the help lines are ones she can call. The phone's time zone comes first, because
// it moves with the phone. The region of her language counts only when the zone says nothing. The
// app will use the App Store country instead. A country we have no lines for gets the directory and
// the public page (doc 13 §5).

const ZONES = {
  'Europe/London': 'GB', 'Europe/Belfast': 'GB', GB: 'GB', 'GB-Eire': 'GB',
  'Europe/Dublin': 'IE', Eire: 'IE',
  'Pacific/Auckland': 'NZ', 'Pacific/Chatham': 'NZ', NZ: 'NZ', 'NZ-CHAT': 'NZ',
  'Pacific/Honolulu': 'US',
};
const US = /^(America\/(New_York|Chicago|Denver|Los_Angeles|Phoenix|Anchorage|Adak|Boise|Detroit|Juneau|Sitka|Yakutat|Nome|Metlakatla|Menominee|Indianapolis|Louisville|Indiana\/\w+|Kentucky\/\w+|North_Dakota\/\w+)|US\/\w+)$/;
const CA = /^(America\/(St_Johns|Halifax|Glace_Bay|Moncton|Goose_Bay|Toronto|Montreal|Nipigon|Thunder_Bay|Iqaluit|Pangnirtung|Atikokan|Winnipeg|Rainy_River|Resolute|Rankin_Inlet|Regina|Swift_Current|Edmonton|Cambridge_Bay|Yellowknife|Inuvik|Creston|Dawson_Creek|Fort_Nelson|Vancouver|Whitehorse|Dawson|Blanc-Sablon)|Canada\/\w+)$/;
const REGIONS = { US: 'US', GB: 'GB', UK: 'GB', CA: 'CA', AU: 'AU', IE: 'IE', NZ: 'NZ' };
// Zones that say nothing about where the phone is.
const SILENT = /^(|UTC|GMT|UCT|Universal|Zulu|Etc\/.*)$/;

/** 'US', 'GB', 'CA', 'AU', 'IE', 'NZ', or 'other'. */
export function countryOf(zone = timeZone(), languages = globalThis.navigator?.languages || []) {
  if (ZONES[zone]) return ZONES[zone];
  if (zone.startsWith('Australia/')) return 'AU';
  if (US.test(zone)) return 'US';
  if (CA.test(zone)) return 'CA';
  if (!SILENT.test(zone)) return 'other';
  for (const tag of languages) {
    const region = String(tag).split(/[-_]/)[1]?.toUpperCase();
    if (REGIONS[region]) return REGIONS[region];
  }
  return 'other';
}

function timeZone() {
  try { return Intl.DateTimeFormat().resolvedOptions().timeZone || ''; } catch { return ''; }
}
