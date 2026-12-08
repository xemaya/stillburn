// Invitations.
//   node server/scripts/invite.js                      one invitation, one seat
//   node server/scripts/invite.js --uses 10 --label tiktok-a
//   node server/scripts/invite.js --list
//   node server/scripts/invite.js --revoke ABCD-EFGH
// BASE_URL sets the link printed (default http://localhost:5280).

import { configFrom, loadDotEnv } from '../src/config.js';
import { openStore } from '../src/store.js';
import { newInviteCode, normalizeInvite } from '../src/app.js';

loadDotEnv();
const cfg = configFrom();
const store = openStore(cfg.dbPath);
const args = process.argv.slice(2);
const opt = (name) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : undefined;
};
const base = (process.env.BASE_URL || `http://localhost:${cfg.port}`).replace(/\/+$/, '');

if (args.includes('--list')) {
  for (const r of store.listInvites()) {
    console.log(`${r.code}  ${String(r.uses).padStart(3)}/${String(r.max_uses).padEnd(3)} ${r.revoked ? 'revoked ' : ''}${r.label || ''}`);
  }
} else if (opt('revoke')) {
  const code = normalizeInvite(opt('revoke'));
  console.log(code && store.revokeInvite(code) ? `revoked ${code}` : 'no such invitation');
} else {
  const maxUses = Math.max(1, Number(opt('uses') || 1));
  const inv = store.createInvite({ code: newInviteCode(), label: opt('label') || null, maxUses });
  console.log(`${inv.code}  ${maxUses} seat${maxUses > 1 ? 's' : ''}${inv.label ? `  ${inv.label}` : ''}`);
  console.log(`${base}/?i=${inv.code}`);
}
store.close();
