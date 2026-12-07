// PROTOTYPE COPY. Every line here is placeholder writing to judge layout and
// tone. None of it is final, and none of it is checked against a tradition.

export const HELD = [
  { key: 'hesitation', line: 'Hesitating before something that matters' },
  { key: 'depletion', line: 'Worn thin by what others need' },
  { key: 'restless', line: 'Restless, and tired of it' }
];

// One reading per relation between the day's branch and the natal branch.
export const READINGS = {
  clash: {
    title: 'Clash',
    text: 'Today’s branch stands directly across from the year you were born under. Plans meet resistance early; let the first reaction pass unanswered and decide after dusk.',
    ward: 'What did you brace against today?'
  },
  harm: {
    title: 'Undertow',
    text: 'Nothing opposes you outright today, yet small things pull sideways. Notice where your attention is spent on what was never yours to fix.',
    ward: 'What pulled at you that was not yours?'
  },
  accord: {
    title: 'Accord',
    text: 'The day’s branch pairs with your own. What you have been circling can be said plainly now, without rehearsal.',
    ward: 'What have you been circling?'
  },
  trine: {
    title: 'Tailwind',
    text: 'The day leans the way you were already facing. Spend it on the unglamorous task you have postponed, not on a new beginning.',
    ward: 'What have you been postponing?'
  },
  same: {
    title: 'Return',
    text: 'The day carries the same branch as your birth year. Old patterns come close enough to be seen; watch them rather than obey them.',
    ward: 'Which old pattern came close today?'
  },
  still: {
    title: 'Still Air',
    text: 'The day neither helps nor hinders. What moves today moves because you moved it.',
    ward: 'What are you still carrying from today?'
  }
};

export const QUADRANTS = [
  { name: 'Azure Dragon', dir: 'East', note: 'a lodge of thresholds' },
  { name: 'Black Tortoise', dir: 'North', note: 'a lodge of storing and waiting' },
  { name: 'White Tiger', dir: 'West', note: 'a lodge of cutting and harvest' },
  { name: 'Vermilion Bird', dir: 'South', note: 'a lodge of being seen' }
];

// The 28 lunar mansions in traditional order, seven per quadrant.
export const MANSIONS = [
  'Horn', 'Neck', 'Root', 'Room', 'Heart', 'Tail', 'Basket',
  'Dipper', 'Ox', 'Maiden', 'Void', 'Rooftop', 'Camp', 'Wall',
  'Stride', 'Bond', 'Stomach', 'Pleiades', 'Net', 'Beak', 'Orion',
  'Well', 'Ghost', 'Willow', 'Star', 'Bow', 'Wings', 'Chariot'
];

// Starting lines offered on the Ward when the paper is blank.
export const WARD_SEEDS = {
  hesitation: ['The reply I keep rehearsing', 'The start I keep delaying'],
  depletion: ['The favor I did not want to do', 'Someone else’s mood I carried home'],
  restless: ['The ten things I half began', 'The scroll I could not put down']
};
