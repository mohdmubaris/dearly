import { HELP_ARTICLES } from '../../manage/js/seed.js';
import { sortArticles } from './articles.js';
import { emptyNotices } from './util.js';

const OFFLINE = 'We cannot reach Dearly right now. Check your connection, then reload this page.';

function createOffline() {
  const fail = async () => {
    throw new Error(OFFLINE);
  };
  return {
    mode: 'offline',
    async session() {
      return null;
    },
    onAuth() {
      return () => {};
    },
    async articles() {
      return sortArticles(HELP_ARTICLES);
    },
    async notices() {
      return emptyNotices();
    },
    signIn: fail,
    async signOut() {
      return null;
    },
    tickets: fail,
    ticket: fail,
    createTicket: fail,
    reply: fail,
    setStatus: fail,
    watch() {
      return () => {};
    },
  };
}

export async function createData() {
  const settings = window.DEARLY || {};
  if (settings.live) {
    try {
      const { createLive } = await import('./live.js');
      return await createLive(settings);
    } catch (error) {
      return createOffline();
    }
  }
  const { createDemo } = await import('./demo.js');
  return createDemo();
}
