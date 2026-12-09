// The first run: the door, the warm-up, the birth night, the guardian appearing, then the main screen.
// Everything after starts and ends at the main screen: tonight's line, tending the lamp, and the asking
// (door, shadow, words, the lot, the reading, the clearing, a lamp) for when something is on her mind.

import { startDust } from './fx.js';
import { h, screen, FAST } from './ui.js';
import { api, local } from './api.js';
import { guessDoor } from './rules.js';
import { gate, arrival, breath, take, warmClose, birth, inviteGuardian } from './opening.js';
import { doors, shadows, tell, confirm } from './asking.js';
import { turnAndRead } from './reading.js';
import { clearing } from './clearing.js';
import { firstLamp, nightly, crisis } from './lamp.js';
import { home, lampState } from './home.js';
import { civilOf, addDays, dayKey } from './rules.js';
import { ASK, LAMP } from './copy.js';
import { say, tap } from './ui.js';

async function askAndRead(chart, warm) {
  // A lamp already lit is kept: the new matter goes to it, and no second lamp is started.
  const lit = !!lampState(local.get().lamp, civilOf(new Date()));
  const door = await doors(guessDoor(new Date()), { note: lit ? ASK.beside : ASK.what });
  if (!door) return {};
  const shadow = await shadows(door);
  if (!shadow) return {};
  const told = await tell(door, shadow);
  if (!told) return {};
  if (told.crisis) return told;
  const matter = await confirm({ door, shadow, text: told.text, guardian: chart.guardian });
  if (matter.crisis) return matter;
  const reading = await turnAndRead({ chart, warm, door, shadow, text: told.text, line: matter.line });
  if (reading.crisis) return reading;
  await clearing(reading.remedy, { line: matter.line, guardian: chart.guardian });
  if (lit) {
    // Held beside the first: the new line joins the lamp, and is named with it each night she tends.
    const lamp = local.get().lamp;
    local.set({ lamp: { ...lamp, also: [...(lamp.also || []), matter.line].slice(-3) } });
    const el = await screen();
    const v = say(el, LAMP.holdsThis, { cls: 'voice small' });
    await v.done;
    await tap(el, { text: 'Rest' });
  } else {
    await firstLamp({ reading, warm });
  }
  return {};
}

async function boot() {
  const params = new URLSearchParams(location.search);
  if (params.has('reset')) local.clear();
  startDust();

  let me = await api.me().catch(() => null);
  if (!me) {
    await gate(params.get('i'));
    me = await api.me();
  }
  // The invitation has done its work; keep it out of the address bar and the history.
  history.replaceState(null, '', location.pathname + (FAST ? '?fast' : ''));

  // ?away=9 pretends she was last here nine days ago, to see the dust.
  if (params.has('away')) {
    const n = Math.max(0, +params.get('away') || 0);
    local.set({ seen: dayKey(addDays(civilOf(new Date()), -n)), dust: undefined });
  }

  // A phone can clear what a page keeps (iOS does after a week unused). The server remembers her
  // guardian and star, never the birth date, so she meets her guardian again instead of starting over.
  // ?reset starts over on purpose; remember that until the new run has its own guardian, so a reload
  // halfway does not bring the old one back.
  if (params.has('reset')) local.set({ fresh: true });
  if (!local.get().fresh && !local.get().chart && me?.user?.guardian && Number.isInteger(me.user.mansion)) {
    local.set({ chart: { natal: me.user.mansion, guardian: me.user.guardian }, invited: true });
  }

  const saved = local.get();
  let { chart, warm, invited } = saved;
  if (!chart) {
    await arrival();
    const b = await breath();
    const t = await take();
    warm = { bucket: b.bucket, ms: b.ms, object: t.object, first: t.first, switched: t.switched };
    local.set({ warm });
    await warmClose();
    chart = await birth();
    local.set({ chart, fresh: undefined });
  }
  // Left halfway through inviting the guardian? Then it appears again.
  if (!invited) {
    await inviteGuardian(chart, warm || {});
    api.profile({ mansion: chart.natal, guardian: chart.guardian }).catch(() => {});
    // The first meeting leaves no dust: she has been here today.
    local.set({ invited: true, seen: dayKey(civilOf(new Date())), dust: 0 });
  }

  // From here on, everything starts and ends at the main screen.
  for (;;) {
    const pick = await home();
    if (pick === 'tend') {
      await nightly(local.get().lamp);
    } else if (pick === 'ask') {
      api.event('ask');
      const out = await askAndRead(chart, warm || {});
      if (out.crisis) {
        api.event('crisis', { where: 'phone' });
        await crisis();
      }
    }
  }
}

boot().catch(async (e) => {
  console.error(e);
  const el = await screen();
  el.append(h('p.voice.small', {}, 'Something went quiet. Come back in a moment.'));
});
