// The first run, start to finish: the door, the warm-up, the guardian, the asking, the lot,
// the reading, the clearing, the first lamp. Coming back on a later night tends the lamp.

import { startDust } from './fx.js';
import { h, screen, FAST } from './ui.js';
import { api, local } from './api.js';
import { civilOf, guessDoor } from './rules.js';
import { gate, arrival, breath, take, warmClose, birth, inviteGuardian } from './opening.js';
import { doors, shadows, tell, confirm, declined, planAhead, theirStar } from './asking.js';
import { turnAndRead } from './reading.js';
import { clearing } from './clearing.js';
import { firstLamp, nightly, sanctuary } from './lamp.js';
import { crisis } from './help.js';
import { beforeTelling } from './consent.js';
import { giveMark, markOf } from './mark.js';
import { lampFor, lampsLeft } from './paywall.js';
import { PAYWALL } from './copy.js';

/** Turned away (doc 12 §10): say so, and go back to the doors. Where it was noticed is all that is kept. */
async function turnAway(out) {
  if (out.local) api.event('decline', { where: 'phone' });
  await declined(out.decline);
  return { again: true };
}

async function askAndRead(chart, warm) {
  const left = await lampsLeft();
  const door = await doors(guessDoor(new Date()), { note: left && left.balance < 1 ? PAYWALL.doors : null });
  const shadow = await shadows(door);
  // The first time her words would go to the model, she is told where they go, and asked (doc 04 §6).
  const ai = await beforeTelling();
  const told = await tell(door, shadow, { ai });
  if (told.crisis) return told;
  if (told.decline) return turnAway(told);
  const matter = await confirm({ door, shadow, text: told.text, guardian: chart.guardian, ai });
  if (matter.crisis) return matter;
  if (matter.decline) return turnAway(matter);
  // A new matter needs a lamp of its own. The first is free; past it, the next is offered here, once
  // she has been heard and before the lot (doc 07 §9.1). Set down for now, she rests.
  if (!(await lampFor())) return { rested: true };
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

  const saved = local.get();
  // A lamp still burning is tended. Once it closes (returned or tied), she can bring something else.
  if (saved.lamp) await nightly(saved.lamp);

  let { chart, warm, invited } = saved;
  if (!chart) {
    await arrival();
    const b = await breath();
    const t = await take();
    warm = { bucket: b.bucket, ms: b.ms, object: t.object, first: t.first, switched: t.switched };
    local.set({ warm });
    await warmClose();
    chart = await birth();
    local.set({ chart });
    api.profile({ mansion: chart.natal, guardian: chart.guardian }).catch(() => {});
  }
  // Left halfway through inviting the guardian? Then it is invited again, from the haze.
  if (!invited) {
    await inviteGuardian(chart, warm || {});
    local.set({ invited: true });
  }

  for (;;) {
    const out = await askAndRead(chart, warm || {});
    if (out.again) continue;
    if (out.rested) {
      await sanctuary();
      continue;
    }
    if (!out.crisis) break;
    // Counted once: here if this phone caught it, on the server if the server or the model did.
    if (out.local) api.event('crisis', { where: 'phone' });
    await crisis();
  }
}

boot().catch(async (e) => {
  console.error(e);
  const el = await screen();
  el.append(h('p.voice.small', {}, 'Something went quiet. Come back in a moment.'));
});
