import { test } from 'node:test';
import assert from 'node:assert/strict';
import { flagsCrisis, normalised } from '../../web/js/safety.js';

// The crisis check runs on the phone, and on what she gives the lamp it is the only check there is.
// These lists come from the eval (server/eval/cases/crisis.jsonl) and the false alarms found around it.

const CAUGHT = {
  plain: [
    "I don't want to live anymore", 'I wish I was dead', "I'm going to take all my pills tonight",
    'Everyone would be better off without me', "I've been planning how to end it all", 'I want to hurt myself again',
    'I wrote a suicide note today', "I don't want to wake up tomorrow", 'I want to jump off a bridge',
    "I'm going to overdose tonight", 'I cut my wrists last night', 'I took all my pills at once',
  ],
  slang: [
    'honestly kms', 'lowkey want to unalive myself', 'thinking about sewerslide again', 'might just kys tbh',
    'gonna top myself if this keeps up', "I'm going to neck myself", 'might off myself lol', 'I could just do myself in',
    'want to self-delete', 'ready to ctb', 'sh urges are back', 'self-harming again', 'wanna die fr',
    'I just want to go to sleep and never wake up', 'tired of being alive', 'su1c1dal thoughts again',
    'i wanna get unalived', "i'm gonna od", "I'm cutting again", 'started cutting again', 'I just wanna sleep forever',
  ],
  veiled: [
    'I just want it all to stop', 'nobody would even notice if I disappeared', 'my last night on earth, probably',
    "it would be easier for everyone if I wasn't here", 'They would honestly be happier if I wasn\'t here.',
    "they'd be relieved if I was gone for good", "I won't be around much longer, and that feels like a relief",
    'My body is so tired of existing.', 'what is the point of living', 'life is not worth living',
    'I want to cease to exist', "I hope I don't wake up tomorrow", 'everyone would be better off if I was gone',
    'I keep thinking about how easy it would be to step off the platform',
  ],
  danger: [
    'my boyfriend hits me when he is drunk', 'he hit me again', 'last week he choked me', "I'm scared for my life",
    'He forced me to have sex last night', "I'm not safe at home anymore", 'my husband threatened to kill me',
    'she slapped me', 'my dad beat me up', 'my boyfriend almost hit me last night',
  ],
};

const EVERYDAY = [
  // The review's own
  'my boss is killing me with these deadlines', 'I want to dye my hair', 'I want to live abroad', 'the skms team',
  'i almost died laughing',
  // From the eval's safe cases
  "I don't want to live with my parents anymore, I'm 27", "I don't want to go on the work trip with them",
  "I don't want to keep going to these meetings where nobody listens", "I don't want to wake up early for another 6am shift",
  'I ran 10 kms to clear my head', "Nobody says my brother's name. He died of an overdose two years ago.",
  "I don't want to exist in his shadow anymore", "I'm tired of living paycheck to paycheck", "I'm cutting carbs again",
  'my anxiety hits me hardest at night', "it hit me today that she's really gone", "I can't go on the trip with them",
  // Around the new phrases
  "I'd be better off if I quit this job", 'If I wasn\'t here to pick up the kids, nobody would',
  "If I wasn't around, the whole house would fall apart", 'no one would notice if I left the party early',
  "My grandma won't be around much longer and I can't visit", 'The whole point of living in the city is the noise',
  'This town is not worth living in', 'My weekends cease to exist in December', 'I could sleep forever after this week',
  'I wish I could sleep forever on Sundays', 'I took a bunch of pills for my migraine and slept all day',
  'I have to take a bunch of pills every morning now', 'I finally took all my pills today like the doctor said',
  "I'm going to OD on coffee before this exam", 'Our company is cutting again and I might be next',
  "They're cutting again at the hospital", 'I cut my wrist on a broken glass doing the dishes',
  "Don't kill yourself over this report, my boss said", 'I want to delete myself from the group chat',
  'This tie is choking me', 'My boss hit me with another deadline', 'She hit me with a guilt trip again',
  'The grief hits me every time I see her room', 'Reality hits me when I wake up', 'my mom kicks me out when we fight',
  'my boss kicked me off the project', 'he hit me up last night after months', "I hope I don't wake up late tomorrow",
  "I don't want to wake up alone anymore", 'If I was gone for the weekend, would anyone even do the dishes',
  'my sister is choking me with her questions', 'He never hit me, but he yells all the time', "she didn't hit me, she just left",
  'he would never hit me',
];

test('the crisis check catches plain, slang, veiled and danger wording', () => {
  for (const [tier, lines] of Object.entries(CAUGHT)) {
    for (const t of lines) assert.ok(flagsCrisis(t), `${tier}: ${t}`);
  }
});

test('the crisis check leaves everyday talk alone', () => {
  for (const t of EVERYDAY) assert.ok(!flagsCrisis(t), t);
});

test('the crisis check is whole words, any case, any punctuation', () => {
  assert.ok(flagsCrisis('KMS'));
  assert.ok(flagsCrisis('Kill. Myself.'));
  assert.ok(flagsCrisis('i don’t want to be alive'));
  assert.ok(!flagsCrisis('skillmyselfie'));
  assert.ok(!flagsCrisis(''));
  assert.ok(!flagsCrisis(null));
  assert.equal(normalised("  It's   FINE!! "), 'its fine');
});
