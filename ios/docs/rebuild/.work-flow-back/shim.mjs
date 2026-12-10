// Globals the browser modules touch at load time, so their pure functions can be called from node.
globalThis.location = { search: '' };
globalThis.window = { devicePixelRatio: 2 };
globalThis.matchMedia = () => ({ matches: false });
// navigator exists in node 22 already
globalThis.document = { fonts: { load: async () => {} }, getElementById: () => null, createElement: () => ({}) };
globalThis.localStorage = { getItem: () => null, setItem: () => {}, removeItem: () => {} };
