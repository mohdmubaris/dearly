import { readStore, writeStore, wait } from '../../manage/js/util.js';
import { HELP_ARTICLES, TICKET_SCRIPTS, ANNOUNCEMENT_SEED } from '../../manage/js/seed.js';
import { sortArticles } from './articles.js';
import { CATEGORIES, LIMITS } from './labels.js';
import { uid, browserLabel, dropStore, emptyNotices, stampOf } from './util.js';

const KEY = 'dearly-support-demo-v1';
const HOUR = 3600000;
const DAY = 24 * HOUR;
const USER = Object.freeze({ id: 'demo-user', email: 'juniper@example.com', name: 'Juniper Moonfield' });

const SAMPLES = [
  { pick: 1, hours: [29, 6], device: 'Android · Pixel 8 · 1.2.0', source: 'app' },
  { pick: 2, hours: [3, 2], device: 'Web · Chrome browser', source: 'web' },
  { pick: 3, hours: [150, 146, 144], device: 'iOS · iPhone 15 · 1.2.0', source: 'app' },
  { pick: 4, hours: [980, 950], device: 'Web · Safari browser', source: 'web' },
];

const iso = (time) => new Date(time).toISOString();
const clone = (value) => JSON.parse(JSON.stringify(value));
const byUpdated = (a, b) => stampOf(b.updated_at) - stampOf(a.updated_at);
const byCreated = (a, b) => stampOf(a.created_at) - stampOf(b.created_at);

function seed() {
  const now = Date.now();
  const tickets = [];
  const messages = [];
  SAMPLES.forEach(({ pick, hours, device, source }) => {
    const script = TICKET_SCRIPTS[pick];
    if (!script) return;
    const id = uid();
    const times = script.m.map((line, step) => now - hours[Math.min(step, hours.length - 1)] * HOUR);
    script.m.forEach((line, step) => {
      const who = line.slice(0, 1);
      messages.push({
        id: uid(),
        ticket_id: id,
        user_id: who === 'u' ? USER.id : 'demo-team',
        from_admin: who !== 'u',
        internal: who === 'n',
        body: line.slice(2),
        attachments: [],
        created_at: iso(times[step]),
      });
    });
    tickets.push({
      id,
      user_id: USER.id,
      email: USER.email,
      subject: script.s,
      category: script.c,
      status: script.st,
      priority: script.p,
      device,
      source,
      created_at: iso(times[0]),
      updated_at: iso(times[times.length - 1]),
    });
  });
  return { version: 1, tickets, messages };
}

const valid = (db) => Boolean(db && db.version === 1 && Array.isArray(db.tickets) && Array.isArray(db.messages));

function load() {
  const saved = readStore(KEY, null);
  if (valid(saved)) return saved;
  const fresh = seed();
  writeStore(KEY, fresh);
  return fresh;
}

export function createDemo() {
  let db = load();
  const listeners = new Set();
  const save = () => writeStore(KEY, db);
  const find = (id) => db.tickets.find((ticket) => ticket.id === id) || null;

  window.addEventListener('storage', (event) => {
    if (event.key !== KEY) return;
    db = load();
    listeners.forEach((fn) => fn('tickets'));
  });

  return {
    mode: 'demo',

    async session() {
      return { ...USER };
    },

    onAuth() {
      return () => {};
    },

    async signIn() {
      return { ...USER };
    },

    async signOut() {
      return null;
    },

    async articles() {
      return sortArticles(HELP_ARTICLES.map((article) => ({ ...article, published: true })));
    },

    async notices() {
      const now = Date.now();
      const out = emptyNotices();
      out.support = { email: '', hours: 'Mon to Fri, 9am to 6pm' };
      out.announcements = ANNOUNCEMENT_SEED
        .map((item, index) => ({
          id: `demo-news-${index + 1}`,
          title: item.title,
          body: item.body,
          level: item.level,
          audience: item.audience,
          active: item.active,
          created_at: iso(now - item.days * DAY),
        }))
        .filter((item) => item.active && (item.audience === 'all' || item.audience === 'paired'))
        .slice(0, 3);
      return out;
    },

    async tickets() {
      await wait(300);
      return db.tickets.slice().sort(byUpdated).map(clone);
    },

    async ticket(id) {
      await wait(240);
      const ticket = find(id);
      if (!ticket) return null;
      const messages = db.messages.filter((message) => message.ticket_id === id && !message.internal).sort(byCreated);
      return { ticket: clone(ticket), messages: clone(messages) };
    },

    async createTicket({ category, subject, body }) {
      await wait(450);
      const title = String(subject || '').trim().slice(0, LIMITS.subject);
      const text = String(body || '').trim().slice(0, LIMITS.message);
      if (!title || !text) throw new Error('Add a subject and a message.');
      const at = iso(Date.now());
      const ticket = {
        id: uid(),
        user_id: USER.id,
        email: USER.email,
        subject: title,
        category: CATEGORIES.includes(category) ? category : 'Question',
        status: 'open',
        priority: 'normal',
        device: `Web · ${browserLabel()}`,
        source: 'web',
        created_at: at,
        updated_at: at,
      };
      db.tickets.push(ticket);
      db.messages.push({ id: uid(), ticket_id: ticket.id, user_id: USER.id, from_admin: false, internal: false, body: text, attachments: [], created_at: at });
      save();
      return { ticket: clone(ticket), sent: true };
    },

    async reply(id, body) {
      await wait(320);
      const ticket = find(id);
      if (!ticket) throw new Error('We could not find this request.');
      if (ticket.status === 'closed') throw new Error('This request is closed. Start a new one instead.');
      const text = String(body || '').trim().slice(0, LIMITS.message);
      if (!text) throw new Error('Write a message first.');
      const message = { id: uid(), ticket_id: id, user_id: USER.id, from_admin: false, internal: false, body: text, attachments: [], created_at: iso(Date.now()) };
      db.messages.push(message);
      ticket.status = 'open';
      ticket.updated_at = message.created_at;
      save();
      return clone(message);
    },

    async setStatus(id, status) {
      await wait(280);
      const ticket = find(id);
      if (!ticket) throw new Error('We could not find this request.');
      if (!['open', 'resolved'].includes(status)) throw new Error('That change is not allowed.');
      ticket.status = status;
      ticket.updated_at = iso(Date.now());
      save();
      return clone(ticket);
    },

    watch(options, fn) {
      listeners.add(fn);
      return () => listeners.delete(fn);
    },

    reset() {
      dropStore(KEY);
      db = load();
    },
  };
}
