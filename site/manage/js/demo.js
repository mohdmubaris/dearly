import { rng, dayKey, DAY, wait, setClock, stamp } from './util.js';
import { KINDS, PLATFORM_LABEL } from './labels.js';
import {
  FIRST_NAMES, LAST_NAMES, DEVICE_NAMES, APP_VERSIONS, HELP_ARTICLES, TICKET_SCRIPTS, CONTENT_SEED, ANNOUNCEMENT_SEED,
} from './seed.js';

const FLAG = 'dearly-manage-demo';
const MINUTE = 60000;
const HOUR = 3600000;
const TOTAL_USERS = 180;
const PAIRS = 68;
const SOLOS = 42;
const KIND_WEIGHT = { profile: 1, fact: 16, day: 5, reminder: 4, bucket: 9, moment: 14, place: 6, note: 11, mood: 18, ping: 34, answer: 15, game: 6, doodle: 3 };
const PAIR_ONLY = new Set(['ping', 'answer', 'game', 'doodle']);
const FIRST_DEVICE = [['android', 0.42], ['ios', 0.76], ['web', 0.86], ['windows', 0.94], ['macos', 1]];
const EXTRA_DEVICE = [['web', 0.34], ['windows', 0.6], ['macos', 0.8], ['ios', 0.9], ['android', 1]];
const AUDIT_MIX = [
  ['user.status', 6], ['user.delete', 3], ['couple.delete', 2], ['devices.revoke', 5], ['announcement.create', 4],
  ['announcement.update', 3], ['announcement.delete', 1], ['content.create', 5], ['content.bulk', 2], ['content.update', 4],
  ['content.delete', 2], ['help.update', 4], ['help.create', 1], ['config.update', 4],
];

function stream(seed) {
  const rand = rng(seed);
  const between = (min, max) => min + rand() * (max - min);
  const hex = (size) => {
    let out = '';
    for (let i = 0; i < size; i += 1) out += Math.floor(rand() * 16).toString(16);
    return out;
  };
  return {
    rand,
    between,
    hex,
    whole: (min, max) => Math.floor(between(min, max + 1)),
    chance: (p) => rand() < p,
    pick: (list) => list[Math.floor(rand() * list.length)],
    uuid: () => `${hex(8)}-${hex(4)}-4${hex(3)}-${'89ab'[Math.floor(rand() * 4)]}${hex(3)}-${hex(12)}`,
    roll: (table) => {
      const value = rand();
      return (table.find(([, edge]) => value < edge) || table[table.length - 1])[0];
    },
    weighted: (table) => {
      const sum = table.reduce((total, [, weight]) => total + weight, 0);
      let value = rand() * sum;
      for (const [name, weight] of table) {
        value -= weight;
        if (value < 0) return name;
      }
      return table[table.length - 1][0];
    },
    shuffle: (list) => {
      for (let i = list.length - 1; i > 0; i -= 1) {
        const j = Math.floor(rand() * (i + 1));
        [list[i], list[j]] = [list[j], list[i]];
      }
      return list;
    },
  };
}

const iso = (ms) => new Date(ms).toISOString();
const copy = (value) => structuredClone(value);
const sum = (counts) => Object.values(counts).reduce((total, n) => total + n, 0);
const has = (text, needle) => String(text || '').toLowerCase().includes(needle);

function midnight(ms) {
  const d = new Date(ms);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

function flagged() {
  try {
    if (new URLSearchParams(location.search).get('demo') === '1') return true;
    return sessionStorage.getItem(FLAG) === '1';
  } catch (error) {
    return false;
  }
}

function setFlag(value) {
  try {
    if (value) sessionStorage.setItem(FLAG, '1');
    else sessionStorage.removeItem(FLAG);
  } catch (error) {
    return;
  }
}

function build(origin) {
  const ids = stream(9001);
  const userIds = Array.from({ length: TOTAL_USERS }, () => ids.uuid());
  const coupleIds = Array.from({ length: PAIRS + SOLOS }, () => ids.uuid());
  const ticketIds = TICKET_SCRIPTS.map(() => ids.uuid());
  const contentIds = CONTENT_SEED.map(() => ids.uuid());
  const announcementIds = ANNOUNCEMENT_SEED.map(() => ids.uuid());

  const D = stream(101);
  const N = stream(202);
  const U = stream(303);
  const C = stream(404);
  const V = stream(505);
  const T = stream(606);
  const A = stream(707);
  const X = stream(808);

  const stamps = [];
  for (let i = 0; i < 30; i += 1) {
    const weekday = new Date(origin - (29 - i) * DAY).getDay();
    const bump = weekday === 0 || weekday === 6 ? 1.1 : 0;
    const count = Math.max(0, Math.round(1.1 + i * 0.045 + bump + (D.rand() - 0.5) * 2.4));
    const start = midnight(origin - (29 - i) * DAY);
    for (let k = 0; k < count; k += 1) {
      stamps.push(start + (i === 29 ? D.between(0.5, 11.4) : D.between(7, 23.5)) * HOUR);
    }
  }
  while (stamps.length < TOTAL_USERS) {
    const days = 30 + Math.floor(390 * D.rand() ** 1.6);
    stamps.push(midnight(origin - days * DAY) + D.between(7, 23.5) * HOUR);
  }
  stamps.length = TOTAL_USERS;
  stamps.sort((a, b) => a - b);

  const names = N.shuffle(FIRST_NAMES.flatMap((first) => LAST_NAMES.map((last) => [first, last]))).slice(0, TOTAL_USERS);

  const users = stamps.map((created, index) => {
    const [first, last] = names[index];
    const roll = U.rand();
    const spread = U.rand();
    let quiet = null;
    if (roll < 0.62) quiet = spread ** 2 * 6.5 * DAY;
    else if (roll < 0.82) quiet = (7 + spread * 22) * DAY;
    else if (roll < 0.97) quiet = (31 + spread * 170) * DAY;
    const seen = quiet === null ? null : Math.min(origin - MINUTE, Math.max(created + 6 * MINUTE, origin - quiet));
    return {
      id: userIds[index],
      email: `${first}.${last}@example.com`.toLowerCase(),
      display_name: `${first} ${last}`,
      role: 'user',
      status: 'active',
      created_at: iso(created),
      last_seen: seen ? iso(seen) : null,
      couple_id: null,
      level: 0.25 + U.rand() ** 1.8 * 2.6,
      counts: {},
    };
  });

  Object.assign(users[0], { email: 'demo.admin@example.com', display_name: 'Demo Admin', role: 'admin', last_seen: iso(origin - 2 * MINUTE) });
  Object.assign(users[7], { role: 'admin', last_seen: iso(origin - 3 * HOUR) });
  Object.assign(users[23], { role: 'admin', last_seen: iso(origin - 26 * HOUR) });

  const suspendable = users.filter((user) => user.role !== 'admin' && origin - stamp(user.created_at) > 12 * DAY);
  const suspended = U.shuffle([...suspendable]).slice(0, 7);
  suspended.forEach((user) => {
    user.status = 'suspended';
    const seen = Math.max(stamp(user.created_at) + HOUR, origin - U.between(3, 40) * DAY);
    user.last_seen = iso(seen);
  });

  const plan = C.shuffle([...Array(PAIRS).fill('pair'), ...Array(SOLOS).fill('solo'), ...Array(TOTAL_USERS - PAIRS * 2 - SOLOS).fill('none')]);
  if (plan[0] !== 'pair') {
    const swap = plan.indexOf('pair');
    [plan[0], plan[swap]] = [plan[swap], plan[0]];
  }

  const couples = [];
  let cursor = 0;
  plan.forEach((kind) => {
    if (kind === 'none') {
      cursor += 1;
      return;
    }
    const first = users[cursor];
    const second = kind === 'pair' ? users[cursor + 1] : null;
    cursor += second ? 2 : 1;
    const createdAt = Math.min(origin - MINUTE, stamp(first.created_at) + C.between(4, 50) * MINUTE);
    const members = [{ user_id: first.id, joined_at: iso(createdAt) }];
    const later = C.between(3, 240) * MINUTE;
    if (second) {
      const joined = Math.min(origin - MINUTE / 2, Math.max(createdAt, stamp(second.created_at)) + later);
      members.push({ user_id: second.id, joined_at: iso(joined) });
    }
    const dated = C.chance(second ? 0.82 : 0.35);
    const back = C.between(60, 3300);
    const couple = {
      id: coupleIds[couples.length],
      join_code: C.hex(6).toUpperCase(),
      started_on: dated ? dayKey(origin - back * DAY) : null,
      created_by: first.id,
      created_at: iso(createdAt),
      members,
    };
    couples.push(couple);
    first.couple_id = couple.id;
    if (second) second.couple_id = couple.id;
  });

  const coupleOf = new Map(couples.map((couple) => [couple.id, couple]));

  users.forEach((user) => {
    const couple = coupleOf.get(user.couple_id);
    const paired = Boolean(couple && couple.members.length === 2);
    const tenure = 0.25 + 0.75 * Math.min(1, (origin - stamp(user.created_at)) / (120 * DAY));
    KINDS.forEach(([kind]) => {
      const jitter = U.between(0.6, 1.4);
      const two = U.chance(0.35);
      if (!user.last_seen || !couple) {
        user.counts[kind] = 0;
      } else if (kind === 'profile') {
        user.counts[kind] = two ? 2 : 1;
      } else {
        let base = KIND_WEIGHT[kind] * user.level * tenure * (paired ? 1 : 0.45);
        if (!paired && PAIR_ONLY.has(kind)) base *= 0.06;
        user.counts[kind] = Math.round(base * jitter);
      }
    });
  });

  const devices = [];
  users.forEach((user) => {
    const count = V.chance(0.34) ? (V.chance(0.22) ? 3 : 2) : 1;
    const used = new Set();
    for (let k = 0; k < count; k += 1) {
      let platform = V.roll(k === 0 ? FIRST_DEVICE : EXTRA_DEVICE);
      if (used.has(platform)) platform = FIRST_DEVICE.map(([name]) => name).find((name) => !used.has(name));
      used.add(platform);
      const name = V.pick(DEVICE_NAMES[platform]);
      const version = V.pick(APP_VERSIONS);
      const gap = V.between(1, 40) * DAY;
      const gone = V.chance(0.06);
      if (!user.last_seen) continue;
      const created = stamp(user.created_at);
      const latest = stamp(user.last_seen);
      const seen = k === 0 ? latest : Math.min(latest, Math.max(created + HOUR, latest - gap));
      devices.push({
        user_id: user.id,
        id: V.hex(16),
        name,
        platform,
        app_version: version,
        last_seen: iso(seen),
        revoked: k > 0 && gone,
        created_at: iso(Math.min(seen, created + k * 9 * DAY + 3 * MINUTE)),
      });
    }
  });

  const admins = users.filter((user) => user.role === 'admin');
  const tickets = [];
  const messages = [];
  TICKET_SCRIPTS.forEach((script, index) => {
    const ages = {
      open: T.rand() ** 1.6 * 3.2 * DAY + 20 * MINUTE,
      pending: T.between(0.3, 6) * DAY,
      resolved: T.between(2, 40) * DAY,
      closed: T.between(15, 110) * DAY,
    };
    const updated = origin - ages[script.st];
    const gaps = script.m.slice(1).map(() => T.between(0.4, 26) * HOUR);
    const created = updated - gaps.reduce((total, gap) => total + gap, 0);
    const pickSeed = T.rand();
    const webRoll = T.rand();
    const browser = T.pick(DEVICE_NAMES.web);
    const helper = T.pick(admins);
    const fits = (user) => {
      if (user.role === 'admin' || !user.last_seen || stamp(user.created_at) > created - HOUR) return false;
      if (script.need === 'suspended') return user.status === 'suspended';
      if (user.status !== 'active') return false;
      if (script.need === 'windows') return devices.some((device) => device.user_id === user.id && device.platform === 'windows');
      return true;
    };
    const pool = users.filter(fits);
    const author = pool.length ? pool[Math.floor(pickSeed * pool.length)] : users[1];
    const own = devices.filter((device) => device.user_id === author.id);
    const device = (script.need === 'windows' && own.find((item) => item.platform === 'windows')) || own[0];
    const web = !script.need && (webRoll < 0.3 || !device);
    const ticket = {
      id: ticketIds[index],
      user_id: author.id,
      email: author.email,
      subject: script.s,
      category: script.c,
      status: script.st,
      priority: script.p,
      device: web || !device ? `Web · ${browser}` : `${PLATFORM_LABEL[device.platform]} · ${device.name} · ${device.app_version}`,
      source: web ? 'web' : 'app',
      created_at: iso(created),
      updated_at: iso(updated),
    };
    tickets.push(ticket);
    let at = created;
    script.m.forEach((line, step) => {
      if (step > 0) at += gaps[step - 1];
      const who = line[0];
      messages.push({
        id: T.uuid(),
        ticket_id: ticket.id,
        user_id: who === 'u' ? author.id : helper.id,
        from_admin: who !== 'u',
        internal: who === 'n',
        body: line.slice(2),
        attachments: [],
        created_at: iso(at),
      });
    });
  });

  const order = {};
  const content = CONTENT_SEED.map(([type, text, category, a = '', b = ''], index) => {
    order[type] = (order[type] || 0) + 10;
    const created = origin - X.between(20, 200) * DAY;
    return {
      id: contentIds[index],
      type,
      text,
      option_a: a,
      option_b: b,
      category,
      active: index % 9 !== 4,
      sort_order: order[type],
      created_at: iso(created),
      updated_at: iso(created + X.between(0, 18) * DAY),
    };
  });

  const announcements = ANNOUNCEMENT_SEED.map((row, index) => ({
    id: announcementIds[index],
    title: row.title,
    body: row.body,
    level: row.level,
    audience: row.audience,
    active: row.active,
    created_by: admins[index % admins.length].id,
    created_at: iso(origin - row.days * DAY - X.between(1, 9) * HOUR),
  }));

  const articles = HELP_ARTICLES.map((row) => ({
    ...row,
    published: true,
    created_at: iso(origin - 190 * DAY),
    updated_at: iso(origin - (20 + row.sort_order / 2) * DAY),
  }));

  const audit = [];
  const record = (admin, action, target, detail, at) => {
    audit.push({ id: A.uuid(), admin_id: admin.id, admin_email: admin.email, action, target, detail, created_at: iso(at) });
  };
  suspended.forEach((user) => {
    record(A.pick(admins), 'user.status', user.email, { from: 'active', to: 'suspended' }, Math.max(stamp(user.last_seen) + HOUR, origin - A.between(1, 44) * DAY));
  });
  record(admins[0], 'user.role', admins[1].email, { from: 'user', to: 'admin' }, origin - 52 * DAY);
  record(admins[0], 'user.role', admins[2].email, { from: 'user', to: 'admin' }, origin - 37 * DAY);
  while (audit.length < 50) {
    const action = A.weighted(AUDIT_MIX);
    const admin = A.chance(0.5) ? admins[0] : A.pick(admins);
    const someone = A.pick(users);
    const at = origin - A.rand() ** 1.4 * 58 * DAY - 9 * MINUTE;
    const piece = A.pick(CONTENT_SEED);
    const notice = A.pick(ANNOUNCEMENT_SEED);
    const article = A.pick(HELP_ARTICLES);
    const size = A.whole(1, 3);
    const flip = A.chance(0.5);
    const ghost = `${A.pick(FIRST_NAMES)}.${A.pick(LAST_NAMES)}@example.com`.toLowerCase();
    const space = A.uuid();
    const key = A.pick(['maintenance', 'min_version', 'support', 'features']);
    const values = {
      maintenance: { on: flip },
      min_version: { value: flip ? '1.1.0' : '1.0.1' },
      support: { hours: 'Mon to Fri, 9am to 6pm' },
      features: { [flip ? 'doodles' : 'capsules']: true },
    };
    if (action === 'user.status') record(admin, action, someone.email, flip ? { from: 'suspended', to: 'active' } : { from: 'active', to: 'suspended' }, at);
    else if (action === 'user.delete') record(admin, action, ghost, {}, at);
    else if (action === 'couple.delete') record(admin, action, space, {}, at);
    else if (action === 'devices.revoke') record(admin, action, someone.email, { count: size }, at);
    else if (action.startsWith('announcement.')) record(admin, action, notice.title, { level: notice.level, audience: notice.audience }, at);
    else if (action === 'content.bulk') record(admin, action, piece[0], { count: size * 6 }, at);
    else if (action.startsWith('content.')) record(admin, action, piece[0], { text: piece[1] }, at);
    else if (action.startsWith('help.')) record(admin, action, article.id, { title: article.title }, at);
    else record(admin, action, key, values[key], at);
  }
  audit.sort((a, b) => stamp(b.created_at) - stamp(a.created_at));

  const totalItems = users.reduce((total, user) => total + sum(user.counts), 0);
  const itemsDaily = [];
  for (let i = 0; i < 30; i += 1) {
    const weekday = new Date(origin - (29 - i) * DAY).getDay();
    const lift = weekday === 0 || weekday === 6 ? 1.28 : 1;
    const noise = X.between(0.84, 1.16);
    itemsDaily.push(Math.round(totalItems * 0.0105 * (0.82 + i * 0.012) * lift * noise * (i === 29 ? 0.46 : 1)));
  }

  const config = {
    maintenance: { on: false, message: '' },
    min_version: { value: '1.0.0' },
    support: { email: 'support@example.com', hours: 'Mon to Fri, 9am to 6pm' },
    features: { games: true, map: true, vault: true, distance: true, doodles: true, capsules: true },
  };

  return { users, couples, devices, tickets, messages, content, announcements, articles, audit, itemsDaily, config };
}

export function createDemo() {
  const noon = new Date();
  noon.setHours(12, 0, 0, 0);
  const origin = noon.getTime();
  const booted = Date.now();
  const clock = () => origin + (Date.now() - booted);
  setClock(clock);

  const db = build(origin);
  const fresh = stream(Math.floor(origin / DAY));
  const me = { id: db.users[0].id, email: db.users[0].email, name: db.users[0].display_name };
  const pause = () => wait(110 + Math.random() * 140);
  const nowIso = () => iso(clock());

  const userById = (id) => db.users.find((user) => user.id === id);
  const coupleById = (id) => db.couples.find((couple) => couple.id === id);

  const log = (action, target, detail = {}) => {
    db.audit.unshift({ id: fresh.uuid(), admin_id: me.id, admin_email: me.email, action, target: String(target), detail, created_at: nowIso() });
  };

  const member = (id) => {
    const user = userById(id);
    return { user_id: id, email: user ? user.email : '', display_name: user ? user.display_name : '' };
  };

  function userRow(user) {
    const couple = coupleById(user.couple_id);
    const partnerId = couple ? couple.members.map((entry) => entry.user_id).find((id) => id !== user.id) : null;
    const partner = partnerId ? userById(partnerId) : null;
    const live = db.devices.filter((device) => device.user_id === user.id && !device.revoked);
    return {
      id: user.id,
      email: user.email,
      display_name: user.display_name,
      role: user.role,
      status: user.status,
      created_at: user.created_at,
      last_seen: user.last_seen,
      couple_id: user.couple_id,
      paired: Boolean(partner),
      partner_email: partner ? partner.email : null,
      devices: live.length,
      platforms: [...new Set(live.map((device) => device.platform))].sort(),
      items: sum(user.counts),
      tickets: db.tickets.filter((ticket) => ticket.user_id === user.id).length,
    };
  }

  function coupleRow(couple) {
    const people = couple.members.map((entry) => userById(entry.user_id)).filter(Boolean);
    const items = people.reduce((total, user) => total + sum(user.counts), 0);
    const seen = people.map((user) => stamp(user.last_seen)).filter(Boolean);
    return {
      id: couple.id,
      join_code: couple.join_code,
      started_on: couple.started_on,
      created_at: couple.created_at,
      members: couple.members.map((entry) => member(entry.user_id)),
      member_count: couple.members.length,
      items,
      last_activity: items && seen.length ? iso(Math.max(...seen) - 4 * MINUTE) : null,
    };
  }

  const inDays = (value, from, to) => {
    const key = dayKey(value);
    return (!from || key >= from) && (!to || key <= to);
  };

  function filterUsers(f) {
    const needle = String(f.q || '').trim().toLowerCase();
    const at = clock();
    const rows = db.users.map(userRow).filter((row) => {
      if (needle && !has(row.email, needle) && !has(row.display_name, needle)) return false;
      if (f.status && row.status !== f.status) return false;
      if (f.role && row.role !== f.role) return false;
      if (f.paired === 'paired' && !row.paired) return false;
      if (f.paired === 'solo' && row.paired) return false;
      if (f.platform && !row.platforms.includes(f.platform)) return false;
      const seen = stamp(row.last_seen);
      if (f.seen === 'today' && !(seen > at - DAY)) return false;
      if (f.seen === '7d' && !(seen > at - 7 * DAY)) return false;
      if (f.seen === '30d' && !(seen > at - 30 * DAY)) return false;
      if (f.seen === 'inactive' && seen > at - 30 * DAY) return false;
      return inDays(row.created_at, f.from, f.to);
    });
    const newest = (a, b) => stamp(b.created_at) - stamp(a.created_at);
    const sorters = {
      recent: (a, b) => stamp(b.last_seen) - stamp(a.last_seen) || newest(a, b),
      newest,
      oldest: (a, b) => -newest(a, b),
      email: (a, b) => a.email.localeCompare(b.email),
    };
    return rows.sort(sorters[f.sort] || sorters.recent);
  }

  function filterCouples(f) {
    const needle = String(f.q || '').trim().toLowerCase();
    const at = clock();
    const rows = db.couples.map(coupleRow).filter((row) => {
      if (needle && !has(JSON.stringify(row.members), needle) && !has(row.join_code, needle)) return false;
      if (f.state === 'paired' && row.member_count !== 2) return false;
      if (f.state === 'waiting' && row.member_count >= 2) return false;
      if (f.state === 'quiet' && stamp(row.last_activity) > at - 30 * DAY) return false;
      return inDays(row.created_at, f.from, f.to);
    });
    const newest = (a, b) => stamp(b.created_at) - stamp(a.created_at);
    const sorters = {
      newest,
      oldest: (a, b) => -newest(a, b),
      active: (a, b) => stamp(b.last_activity) - stamp(a.last_activity) || newest(a, b),
      items: (a, b) => b.items - a.items || newest(a, b),
    };
    return rows.sort(sorters[f.sort] || sorters.newest);
  }

  const page = (rows, f) => {
    const skip = Math.max(0, Number(f.skip) || 0);
    const limit = Math.max(1, Math.min(Number(f.limit) || 25, 1000));
    return { rows: copy(rows.slice(skip, skip + limit)), total: rows.length };
  };

  function dropCouplesWithoutMembers() {
    db.couples = db.couples.filter((couple) => couple.members.length > 0);
  }

  const api = {
    demo: true,
    me,

    async session() {
      return flagged() ? me : null;
    },

    enter() {
      setFlag(true);
      return me;
    },

    async signIn() {
      throw new Error('Sign-in needs a connected backend.');
    },

    async signOut() {
      setFlag(false);
    },

    async stats() {
      await pause();
      const at = clock();
      const today = midnight(at);
      const byKind = {};
      db.users.forEach((user) => {
        Object.entries(user.counts).forEach(([kind, count]) => {
          if (count) byKind[kind] = (byKind[kind] || 0) + count;
        });
      });
      const live = db.devices.filter((device) => !device.revoked);
      const byPlatform = {};
      live.forEach((device) => {
        byPlatform[device.platform] = (byPlatform[device.platform] || 0) + 1;
      });
      const signups = Array(30).fill(0);
      db.users.forEach((user) => {
        const back = Math.round((today - midnight(stamp(user.created_at))) / DAY);
        if (back >= 0 && back < 30) signups[29 - back] += 1;
      });
      return {
        users_total: db.users.length,
        users_active_7d: db.users.filter((user) => stamp(user.last_seen) > at - 7 * DAY).length,
        users_new_7d: db.users.filter((user) => stamp(user.created_at) > at - 7 * DAY).length,
        users_suspended: db.users.filter((user) => user.status === 'suspended').length,
        couples_total: db.couples.length,
        couples_paired: db.couples.filter((couple) => couple.members.length === 2).length,
        items_total: sum(byKind),
        items_new_7d: db.itemsDaily.slice(-7).reduce((total, n) => total + n, 0),
        items_by_kind: byKind,
        tickets_open: db.tickets.filter((ticket) => ticket.status === 'open' || ticket.status === 'pending').length,
        tickets_total: db.tickets.length,
        devices_total: live.length,
        devices_by_platform: byPlatform,
        signups_daily: signups,
        items_daily: [...db.itemsDaily],
      };
    },

    async users(f = {}) {
      await pause();
      return page(filterUsers(f), f);
    },

    async userDetail(id) {
      await pause();
      const user = userById(id);
      if (!user) throw new Error('This account no longer exists.');
      const couple = coupleById(user.couple_id);
      const { level, counts, couple_id: skip, ...profile } = user;
      return copy({
        profile,
        devices: db.devices.filter((device) => device.user_id === id).sort((a, b) => stamp(b.last_seen) - stamp(a.last_seen)),
        couple: couple
          ? { id: couple.id, started_on: couple.started_on, created_at: couple.created_at, members: couple.members.map((entry) => member(entry.user_id)) }
          : null,
        counts: Object.fromEntries(Object.entries(counts).filter(([, count]) => count > 0)),
        tickets: db.tickets
          .filter((ticket) => ticket.user_id === id)
          .sort((a, b) => stamp(b.updated_at) - stamp(a.updated_at))
          .map((ticket) => ({ id: ticket.id, subject: ticket.subject, status: ticket.status, updated_at: ticket.updated_at })),
      });
    },

    async setUserStatus(id, status) {
      await pause();
      const user = userById(id);
      if (!user) throw new Error('This account no longer exists.');
      if (user.status === status) return;
      log('user.status', user.email, { from: user.status, to: status });
      user.status = status;
    },

    async setUserRole(id, role) {
      await pause();
      const user = userById(id);
      if (!user) throw new Error('This account no longer exists.');
      if (user.role === role) return;
      if (user.role === 'admin' && db.users.filter((entry) => entry.role === 'admin').length <= 1) throw new Error('Keep at least one admin');
      log('user.role', user.email, { from: user.role, to: role });
      user.role = role;
    },

    async revokeDevices(id) {
      await pause();
      const user = userById(id);
      if (!user) throw new Error('This account no longer exists.');
      const live = db.devices.filter((device) => device.user_id === id && !device.revoked);
      live.forEach((device) => {
        device.revoked = true;
      });
      log('devices.revoke', user.email, { count: live.length });
      return live.length;
    },

    async deleteUser(id) {
      await pause();
      if (id === me.id) throw new Error('You can\'t delete your own account here');
      const user = userById(id);
      if (!user) throw new Error('This account no longer exists.');
      log('user.delete', user.email);
      const gone = new Set(db.tickets.filter((ticket) => ticket.user_id === id).map((ticket) => ticket.id));
      db.users = db.users.filter((entry) => entry.id !== id);
      db.devices = db.devices.filter((device) => device.user_id !== id);
      db.tickets = db.tickets.filter((ticket) => !gone.has(ticket.id));
      db.messages = db.messages.filter((message) => !gone.has(message.ticket_id));
      db.couples.forEach((couple) => {
        couple.members = couple.members.filter((entry) => entry.user_id !== id);
      });
      dropCouplesWithoutMembers();
    },

    async couples(f = {}) {
      await pause();
      return page(filterCouples(f), f);
    },

    async coupleDetail(row) {
      await pause();
      const couple = coupleById(row.id);
      if (!couple) throw new Error('This space no longer exists.');
      const counts = {};
      const members = couple.members.map((entry) => {
        const user = userById(entry.user_id);
        Object.entries(user.counts).forEach(([kind, count]) => {
          if (count) counts[kind] = (counts[kind] || 0) + count;
        });
        return { user_id: user.id, email: user.email, display_name: user.display_name, status: user.status, last_seen: user.last_seen, items: sum(user.counts) };
      });
      return copy({ members, counts });
    },

    async deleteCouple(id) {
      await pause();
      const couple = coupleById(id);
      if (!couple) throw new Error('This space no longer exists.');
      log('couple.delete', id);
      couple.members.forEach((entry) => {
        const user = userById(entry.user_id);
        if (!user) return;
        user.couple_id = null;
        Object.keys(user.counts).forEach((kind) => {
          user.counts[kind] = 0;
        });
      });
      db.couples = db.couples.filter((entry) => entry.id !== id);
    },

    async tickets(f = {}) {
      await pause();
      const needle = String(f.q || '').trim().toLowerCase();
      const base = db.tickets.filter((ticket) => {
        if (needle && !has(ticket.subject, needle) && !has(ticket.email, needle)) return false;
        if (f.priority && ticket.priority !== f.priority) return false;
        if (f.category && ticket.category !== f.category) return false;
        if (f.source && ticket.source !== f.source) return false;
        return inDays(ticket.created_at, f.from, f.to);
      });
      const counts = { all: base.length, open: 0, pending: 0, resolved: 0, closed: 0 };
      base.forEach((ticket) => {
        counts[ticket.status] += 1;
      });
      const list = base
        .filter((ticket) => !f.status || ticket.status === f.status)
        .sort((a, b) => stamp(b.updated_at) - stamp(a.updated_at));
      return { ...page(list, f), counts };
    },

    async ticket(id) {
      await pause();
      const ticket = db.tickets.find((entry) => entry.id === id);
      if (!ticket) throw new Error('This request no longer exists.');
      const user = userById(ticket.user_id);
      return copy({
        ticket,
        messages: db.messages.filter((message) => message.ticket_id === id).sort((a, b) => stamp(a.created_at) - stamp(b.created_at)),
        requester: user ? { id: user.id, email: user.email, display_name: user.display_name, status: user.status } : null,
      });
    },

    async reply(id, body, internal) {
      await pause();
      const ticket = db.tickets.find((entry) => entry.id === id);
      if (!ticket) throw new Error('This request no longer exists.');
      const message = {
        id: fresh.uuid(),
        ticket_id: id,
        user_id: me.id,
        from_admin: true,
        internal: Boolean(internal),
        body,
        attachments: [],
        created_at: nowIso(),
      };
      db.messages.push(message);
      ticket.updated_at = message.created_at;
      if (!internal) ticket.status = 'pending';
      return copy(message);
    },

    async updateTicket(id, changes) {
      await pause();
      const ticket = db.tickets.find((entry) => entry.id === id);
      if (!ticket) throw new Error('This request no longer exists.');
      if (changes.status && changes.status !== ticket.status) {
        ticket.status = changes.status;
        ticket.updated_at = nowIso();
      }
      if (changes.priority) ticket.priority = changes.priority;
      return copy(ticket);
    },

    watchSupport() {
      return () => {};
    },

    async articles() {
      await pause();
      return copy([...db.articles].sort((a, b) => a.sort_order - b.sort_order));
    },

    async saveArticle(row, isNew) {
      await pause();
      const at = nowIso();
      const existing = db.articles.find((entry) => entry.id === row.id);
      if (isNew) {
        if (existing) throw new Error('An article with this ID already exists.');
        db.articles.push({ ...row, created_at: at, updated_at: at });
        log('help.create', row.id, { title: row.title });
      } else {
        if (!existing) throw new Error('This article no longer exists.');
        Object.assign(existing, row, { updated_at: at });
        log('help.update', row.id, { title: row.title });
      }
      return copy(db.articles.find((entry) => entry.id === row.id));
    },

    async deleteArticle(row) {
      await pause();
      db.articles = db.articles.filter((entry) => entry.id !== row.id);
      log('help.delete', row.id, { title: row.title });
    },

    async content() {
      await pause();
      return copy(db.content);
    },

    async saveContent(row) {
      await pause();
      const at = nowIso();
      if (row.id) {
        const existing = db.content.find((entry) => entry.id === row.id);
        if (!existing) throw new Error('This row no longer exists.');
        Object.assign(existing, row, { updated_at: at });
        log('content.update', existing.type, { text: existing.text, active: existing.active });
        return copy(existing);
      }
      const created = { option_a: '', option_b: '', category: '', active: true, sort_order: 0, ...row, id: fresh.uuid(), created_at: at, updated_at: at };
      db.content.push(created);
      log('content.create', created.type, { text: created.text });
      return copy(created);
    },

    async addContent(rows) {
      await pause();
      const at = nowIso();
      rows.forEach((row) => {
        db.content.push({ option_a: '', option_b: '', category: '', active: true, sort_order: 0, ...row, id: fresh.uuid(), created_at: at, updated_at: at });
      });
      if (rows.length) log('content.bulk', rows[0].type, { count: rows.length });
      return rows.length;
    },

    async deleteContent(row) {
      await pause();
      db.content = db.content.filter((entry) => entry.id !== row.id);
      log('content.delete', row.type, { text: row.text });
    },

    async announcements() {
      await pause();
      return copy([...db.announcements].sort((a, b) => stamp(b.created_at) - stamp(a.created_at)));
    },

    async saveAnnouncement(row) {
      await pause();
      if (row.id) {
        const existing = db.announcements.find((entry) => entry.id === row.id);
        if (!existing) throw new Error('This announcement no longer exists.');
        Object.assign(existing, row);
        log('announcement.update', existing.title, { level: existing.level, audience: existing.audience, active: existing.active });
        return copy(existing);
      }
      const created = { ...row, id: fresh.uuid(), created_by: me.id, created_at: nowIso() };
      db.announcements.push(created);
      log('announcement.create', created.title, { level: created.level, audience: created.audience });
      return copy(created);
    },

    async deleteAnnouncement(row) {
      await pause();
      db.announcements = db.announcements.filter((entry) => entry.id !== row.id);
      log('announcement.delete', row.title);
    },

    async audit(f = {}) {
      await pause();
      const needle = String(f.q || '').trim().toLowerCase();
      const rows = db.audit.filter((entry) => {
        if (needle && !has(entry.target, needle) && !has(entry.action, needle) && !has(entry.admin_email, needle)) return false;
        if (f.action && entry.action !== f.action) return false;
        if (f.admin && entry.admin_email !== f.admin) return false;
        return inDays(entry.created_at, f.from, f.to);
      });
      return page(rows, f);
    },

    async config() {
      await pause();
      return copy(db.config);
    },

    async saveConfig(key, value) {
      await pause();
      db.config[key] = copy(value);
      log('config.update', key, copy(value));
      return copy(value);
    },

    async admins() {
      await pause();
      return copy(filterUsers({ role: 'admin', sort: 'email' }));
    },
  };

  return api;
}
