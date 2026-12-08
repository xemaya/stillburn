// The first run, start to finish: the door, the warm-up, the guardian, the asking, the lot,
// the reading, the clearing, the first lamp. Coming back on a later night tends the lamp.

import { startDust } from './fx.js';
import { h, screen, FAST } from './ui.js';
import { api, local } from './api.js';
import { guessDoor } from './rules.js';
import { gate, arrival, breath, take, warmClose, birth, inviteGuardian } from './opening.js';
import { doors, shadows, tell, confirm } from './asking.js';
import { turnAndRead } from './reading.js';
import { clearing } from './clearing.js';
import { firstLamp, nightly, crisis } from './lamp.js';

async function askAndRead(chart, warm) {
  const door = await doors(guessDoor(new Date()));
  const shadow = await shadows(door);
  const told = await tell(door, shadow);
  if (told.crisis) return told;
  const matter = await confirm({ door, shadow, text: told.text, guardian: chart.guardian });
  if (matter.crisis) return matter;
  const reading = await turnAndRead({ chart, warm, door, shadow, text: told.text, line: matter.line });
  if (reading.crisis) return reading;
  await clearing(reading.remedy, { line: matter.line, guardian: chart.guardian });
  await firstLamp({ reading, warm });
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
  if (saved.lamp) return nightly(saved.lamp);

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
    if (!out.crisis) break;
    api.event('crisis', { where: 'phone' });
    await crisis();
  }
}

boot().catch(async (e) => {
  console.error(e);
  const el = await screen();
  el.append(h('p.voice.small', {}, 'Something went quiet. Come back in a moment.'));
});
