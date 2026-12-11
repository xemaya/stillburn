// The first run: the door, the warm-up, the birth night, the guardian appearing, then the main screen.
// Everything after starts and ends at the main screen: tonight's line, tending the lamp (its later nights,
// the seventh, the vow returned), and, when no lamp is burning, the asking (door, shadow, words, the
// plan, the lot, the reading, the clearing, a mark, a lamp) for when something is on her mind.

import { startDust } from './fx.js';
import { h, screen, FAST } from './ui.js';
import { api, local } from './api.js';
import { addDays, civilOf, dayKey, guessDoor } from './rules.js';
import { gate, arrival, breath, take, warmClose, birth, inviteGuardian } from './opening.js';
import { doors, shadows, tell, confirm, declined, planAhead, theirStar } from './asking.js';
import { turnAndRead } from './reading.js';
import { clearing } from './clearing.js';
import { firstLamp, nightly } from './lamp.js';
import { crisis } from './help.js';
import { beforeTelling } from './consent.js';
import { giveMark, markOf } from './mark.js';
import { lampFor, lampsLeft } from './paywall.js';
import { home } from './home.js';
import { PAYWALL } from './copy.js';

/** Turned away (doc 12 §10): say so, and go back to the doors. Where it was noticed is all that is kept. */
async function turnAway(out) {
  if (out.local) api.event('decline', { where: 'phone' });
  await declined(out.decline);
  return { again: true };
}

/**
 * Something on her mind, from the main screen when no lamp is burning. Every step before her words are
 * given has a way back to the main screen ({}). { again }: turned away, back to the doors.
 */
async function askAndRead(chart, warm) {
  const left = await lampsLeft();
  const door = await doors(guessDoor(new Date()), { note: left && left.balance < 1 ? PAYWALL.doors : null });
  if (!door) return {};
  const shadow = await shadows(door);
  if (!shadow) return {};
  // The first time her words would go to the model, she is told where they go, and asked (doc 04 §6).
  const ai = await beforeTelling();
  const told = await tell(door, shadow, { ai });
  if (!told) return {};
  if (told.crisis) return told;
  if (told.decline) return turnAway(told);
  const matter = await confirm({ door, shadow, text: told.text, guardian: chart.guardian, ai });
  if (matter.crisis) return matter;
  if (matter.decline) return turnAway(matter);
  // A new matter needs a lamp of its own. The first is free; past it, the next is offered here, once
  // she has been heard and before the lot (doc 07 §9.1). Set down for now, back to the main screen.
  if (!(await lampFor())) return {};
  const sealed = civilOf(new Date());
  let { plan } = matter;
  await planAhead({ plan, guardian: chart.guardian, sealed });
  // Between: their star, if she knows their birthday. If not, the lot speaks alone.
  const between = plan.route === 'between' ? await theirStar(chart.natal) : null;
  if (plan.route === 'between' && !between) plan = { ...plan, route: 'knot' };
  const reading = await turnAndRead({
    chart, warm, door, shadow, text: told.text, line: matter.line, plan, between, matter: matter.matter, sealed, ai,
  });
  if (reading.crisis) return reading;
  if (reading.decline) return turnAway(reading);
  await clearing(reading.remedy, { line: matter.line, guardian: chart.guardian });
  // A mark for the day she walks in, or the night the stars chose: given with the lamp.
  const mark = markOf({ plan, reading, chart, sealed });
  if (mark) await giveMark(mark, { lampLit: reading.remedy === 'lamp' });
  await firstLamp({ reading: { ...reading, mark: mark && { label: mark.label, day: mark.day } }, warm });
  return {};
}

/**
 * Her account, or null when the server says there is none. A server restarting or a connection dropping is not
 * the same as no account: ask again a few times before giving up, so she is not sent back to the invitation.
 */
async function accountOrNone() {
  for (const wait of [1000, 2000, 4000, 8000]) {
    try { return await api.me(); } catch { await new Promise((r) => setTimeout(r, wait)); }
  }
  return api.me();
}

async function boot() {
  const params = new URLSearchParams(location.search);
  if (params.has('reset')) local.clear();
  startDust();

  let me = await accountOrNone();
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
    let pick = await home();
    // After the vow is returned she may bring something else at once.
    if (pick === 'tend' && (await nightly(local.get().lamp)) === 'bring') pick = 'ask';
    if (pick !== 'ask') continue;
    api.event('ask');
    for (;;) {
      const out = await askAndRead(chart, warm || {});
      if (out.again) continue;
      if (out.crisis) {
        // Counted once: here if this phone caught it, on the server if the server or the model did.
        if (out.local) api.event('crisis', { where: 'phone' });
        await crisis();
      }
      break;
    }
  }
}

boot().catch(async (e) => {
  console.error(e);
  const el = await screen();
  el.append(h('p.voice.small', {}, 'Something went quiet. Come back in a moment.'));
});
