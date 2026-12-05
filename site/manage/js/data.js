import { createDemo } from './demo.js';

export let api = null;

export async function initData() {
  const settings = window.DEARLY || {};
  if (settings.live) {
    const { createLive } = await import('./live.js');
    api = await createLive(settings);
  } else {
    api = createDemo();
  }
  return api;
}
