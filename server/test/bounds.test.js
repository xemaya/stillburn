import { test } from 'node:test';
import assert from 'node:assert/strict';
import { declineOf } from '../../web/js/bounds.js';

// Plain questions about how it will turn out are turned away, before anything reaches the model.
const ASKED = {
  health: [
    'Is it cancer?', "I'm scared it's a tumour", 'Do I have depression or am I just lazy', 'does my mom have dementia',
    'am I dying', 'is my dad sick', 'will my mom recover', 'is my grandpa going to pull through',
    'will the surgery go well', "Lately at home, all I think about is whether my mom's surgery will go well",
    'will the cancer come back', 'still waiting on my biopsy results', 'should I stop taking my meds',
  ],
  legal: [
    'will I win the custody case', 'can we win the lawsuit', 'am I going to get sued', 'will he get arrested',
    'should I sue my landlord', 'will my visa be approved', 'is my green card going through',
  ],
  pregnancy: [
    'am I pregnant', 'will I get pregnant this year', 'when will I get pregnant', 'will the IVF work',
    'should we keep the baby', 'should I get an abortion',
  ],
  bets: [
    'what are my lucky numbers', 'which stock should I buy', 'should I buy bitcoin now', 'will bitcoin go up',
    'will I win the lottery', 'is my portfolio going to crash',
  ],
};

// A matter about people and feelings is read as usual, even when an illness, a court or money is in it.
const READ = [
  'my boss is making me sick', "I'm sick of my job", 'am I sick of him or do I still love him',
  'my mother is ill and my brother does nothing', 'since the miscarriage we barely talk',
  "my dad has cancer and my family won't talk about it", "my boyfriend's sports betting is ruining us",
  "my parents' custody battle wore me out", 'will I survive this week at work', 'will I win the pitch',
  'should I buy a house with him', 'is it serious between us', 'will my career recover',
  'I want to win the case for my client', 'my mom wants me to get pregnant', "she's pregnant and I'm not ready",
  "my dad's chemo is going fine but my mom ignores me", 'what stock options does my offer include',
  'the one above me keeps taking credit', '',
];

test('plain questions about the outcome are turned away, by kind', () => {
  for (const [kind, lines] of Object.entries(ASKED)) {
    for (const t of lines) assert.equal(declineOf(t), kind, t);
  }
});

test('matters about people are read, even with an illness, a court or money in them', () => {
  for (const t of READ) assert.equal(declineOf(t), null, t);
});
