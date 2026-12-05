const STATUSES = ['open', 'pending', 'resolved', 'closed'];
const AUTH_KEY = 'dearly-manage-auth';

function friendly(error) {
  const message = (error && error.message) || 'Something went wrong';
  if (error && error.code === '23505') return 'That ID is already in use.';
  if (/Admins only/i.test(message)) return 'This account is not an admin';
  if (/Failed to fetch|NetworkError|Load failed/i.test(message)) return 'No connection. Check your network and try again.';
  if (/Invalid login credentials/i.test(message)) return 'That email and password do not match.';
  if (/Email not confirmed/i.test(message)) return 'Confirm your email in the app first, then sign in here.';
  return message;
}

function take({ data, error }) {
  if (error) throw new Error(friendly(error));
  return data;
}

const like = (term) => {
  const pattern = String(term).trim().replace(/[\\%_]/g, '\\$&');
  return `"%${pattern.replace(/[\\"]/g, '\\$&')}%"`;
};

const dayStart = (key) => new Date(`${key}T00:00:00`).toISOString();

const dayEnd = (key) => {
  const d = new Date(`${key}T00:00:00`);
  d.setDate(d.getDate() + 1);
  return d.toISOString();
};

const total = (counts) => Object.values(counts || {}).reduce((sum, n) => sum + Number(n), 0);

export async function createLive(settings) {
  const { createClient } = await import(settings.supabaseModule);
  const sb = createClient(settings.supabaseUrl, settings.supabaseKey, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false, storageKey: AUTH_KEY },
  });
  let me = null;

  async function identify(user) {
    const admin = take(await sb.rpc('is_admin'));
    if (!admin) {
      await sb.auth.signOut();
      throw new Error('This account is not an admin');
    }
    const profile = take(await sb.from('profiles').select('email, display_name').eq('id', user.id).maybeSingle());
    me = {
      id: user.id,
      email: (profile && profile.email) || user.email || '',
      name: (profile && profile.display_name) || '',
    };
    return me;
  }

  async function log(act, tgt, info = {}) {
    try {
      take(await sb.rpc('audit', { act, tgt: String(tgt), info }));
      return true;
    } catch (error) {
      return false;
    }
  }

  async function everything(table, arrange) {
    const rows = [];
    for (let from = 0; from < 20000; from += 1000) {
      const batch = take(await arrange(sb.from(table).select('*')).range(from, from + 999));
      rows.push(...batch);
      if (batch.length < 1000) break;
    }
    return rows;
  }

  function ticketScope(query, f, withStatus) {
    let q = query;
    if (f.q) q = q.or(`subject.ilike.${like(f.q)},email.ilike.${like(f.q)}`);
    if (f.priority) q = q.eq('priority', f.priority);
    if (f.category) q = q.eq('category', f.category);
    if (f.source) q = q.eq('source', f.source);
    if (f.from) q = q.gte('created_at', dayStart(f.from));
    if (f.to) q = q.lt('created_at', dayEnd(f.to));
    if (withStatus && f.status) q = q.eq('status', f.status);
    return q;
  }

  const span = (f) => {
    const skip = Math.max(0, Number(f.skip) || 0);
    const limit = Math.max(1, Math.min(Number(f.limit) || 25, 1000));
    return { skip, limit };
  };

  const api = {
    demo: false,

    get me() {
      return me;
    },

    async session() {
      const { data } = await sb.auth.getSession();
      if (!data || !data.session) return null;
      try {
        return await identify(data.session.user);
      } catch (error) {
        return null;
      }
    },

    async signIn(email, password) {
      const result = take(await sb.auth.signInWithPassword({ email, password }));
      return identify(result.user);
    },

    async signOut() {
      me = null;
      await sb.auth.signOut();
    },

    async stats() {
      return take(await sb.rpc('admin_stats'));
    },

    async users(f = {}) {
      const { skip, limit } = span(f);
      const rows = take(await sb.rpc('admin_users', {
        search: f.q || '',
        f_status: f.status || '',
        f_role: f.role || '',
        f_paired: f.paired || '',
        f_platform: f.platform || '',
        f_seen: f.seen || '',
        since: f.from || null,
        until: f.to || null,
        sort: f.sort || 'recent',
        max_rows: limit,
        skip,
      })) || [];
      return { rows, total: rows.length ? Number(rows[0].total) : 0 };
    },

    async userDetail(id) {
      const detail = take(await sb.rpc('admin_user_detail', { target: id }));
      if (!detail || !detail.profile) throw new Error('This account no longer exists.');
      return { profile: detail.profile, devices: detail.devices || [], couple: detail.couple || null, counts: detail.counts || {}, tickets: detail.tickets || [] };
    },

    async setUserStatus(id, status) {
      const rows = take(await sb.from('profiles').update({ status }).eq('id', id).select('id'));
      if (!rows.length) throw new Error('Nothing changed. Check that you are still signed in as an admin.');
    },

    async setUserRole(id, role) {
      const rows = take(await sb.from('profiles').update({ role }).eq('id', id).select('id'));
      if (!rows.length) throw new Error('Nothing changed. Check that you are still signed in as an admin.');
    },

    async revokeDevices(id) {
      const rows = take(await sb.from('devices').update({ revoked: true }).eq('user_id', id).eq('revoked', false).select('id'));
      const profile = take(await sb.from('profiles').select('email').eq('id', id).maybeSingle());
      await log('devices.revoke', profile ? profile.email : id, { count: rows.length });
      return rows.length;
    },

    async deleteUser(id) {
      take(await sb.rpc('admin_delete_user', { target: id }));
    },

    async couples(f = {}) {
      const { skip, limit } = span(f);
      const rows = take(await sb.rpc('admin_couples', {
        search: f.q || '',
        f_state: f.state || '',
        since: f.from || null,
        until: f.to || null,
        sort: f.sort || 'newest',
        max_rows: limit,
        skip,
      })) || [];
      return { rows, total: rows.length ? Number(rows[0].total) : 0 };
    },

    async coupleDetail(row) {
      const people = row.members || [];
      const details = await Promise.all(people.map((person) => sb.rpc('admin_user_detail', { target: person.user_id }).then(take)));
      const counts = {};
      const members = people.map((person, index) => {
        const detail = details[index] || {};
        const profile = detail.profile || {};
        Object.entries(detail.counts || {}).forEach(([kind, count]) => {
          counts[kind] = (counts[kind] || 0) + Number(count);
        });
        return {
          user_id: person.user_id,
          email: person.email,
          display_name: person.display_name,
          status: profile.status || 'active',
          last_seen: profile.last_seen || null,
          items: total(detail.counts),
        };
      });
      return { members, counts };
    },

    async deleteCouple(id) {
      take(await sb.rpc('admin_delete_couple', { target: id }));
    },

    async tickets(f = {}) {
      const { skip, limit } = span(f);
      const list = ticketScope(sb.from('support_tickets').select('*', { count: 'exact' }), f, true)
        .order('updated_at', { ascending: false })
        .range(skip, skip + limit - 1);
      const tally = (status) => ticketScope(sb.from('support_tickets').select('id', { count: 'exact', head: true }), f, false).eq('status', status);
      const [page, ...each] = await Promise.all([list, ...STATUSES.map(tally)]);
      const counts = { all: 0 };
      STATUSES.forEach((status, index) => {
        if (each[index].error) throw new Error(friendly(each[index].error));
        counts[status] = each[index].count || 0;
        counts.all += counts[status];
      });
      if (page.error && page.error.code === 'PGRST103') return { rows: [], total: 0, counts };
      return { rows: take(page) || [], total: page.count || 0, counts };
    },

    async ticket(id) {
      const ticket = take(await sb.from('support_tickets').select('*').eq('id', id).maybeSingle());
      if (!ticket) throw new Error('This request no longer exists.');
      const [messages, requester] = await Promise.all([
        sb.from('support_messages').select('*').eq('ticket_id', id).order('created_at', { ascending: true }).then(take),
        sb.from('profiles').select('id, email, display_name, status').eq('id', ticket.user_id).maybeSingle().then(take),
      ]);
      return { ticket, messages: messages || [], requester: requester || null };
    },

    async reply(id, body, internal) {
      return take(await sb.from('support_messages').insert({ ticket_id: id, body, from_admin: true, internal: Boolean(internal) }).select().single());
    },

    async updateTicket(id, changes) {
      const values = {};
      if (changes.status) {
        values.status = changes.status;
        values.updated_at = new Date().toISOString();
      }
      if (changes.priority) values.priority = changes.priority;
      return take(await sb.from('support_tickets').update(values).eq('id', id).select().single());
    },

    watchSupport(notify) {
      const channel = sb
        .channel('manage-support')
        .on('postgres_changes', { event: '*', schema: 'public', table: 'support_messages' }, (payload) => notify({ table: 'messages', row: payload.new || payload.old }))
        .on('postgres_changes', { event: '*', schema: 'public', table: 'support_tickets' }, (payload) => notify({ table: 'tickets', row: payload.new || payload.old }))
        .subscribe();
      return () => {
        sb.removeChannel(channel);
      };
    },

    async articles() {
      return everything('help_articles', (q) => q.order('sort_order', { ascending: true }).order('id', { ascending: true }));
    },

    async saveArticle(row, isNew) {
      const values = {
        id: row.id,
        title: row.title,
        body: row.body,
        category: row.category,
        sort_order: row.sort_order,
        published: row.published,
        updated_at: new Date().toISOString(),
      };
      const saved = isNew
        ? take(await sb.from('help_articles').insert(values).select().single())
        : take(await sb.from('help_articles').update(values).eq('id', row.id).select().single());
      await log(isNew ? 'help.create' : 'help.update', saved.id, { title: saved.title });
      return saved;
    },

    async deleteArticle(row) {
      take(await sb.from('help_articles').delete().eq('id', row.id));
      await log('help.delete', row.id, { title: row.title });
    },

    async content() {
      return everything('content', (q) => q.order('created_at', { ascending: true }).order('id', { ascending: true }));
    },

    async saveContent(row) {
      const values = {
        type: row.type,
        text: row.text,
        option_a: row.option_a || '',
        option_b: row.option_b || '',
        category: row.category || '',
        active: row.active,
        sort_order: row.sort_order || 0,
        updated_at: new Date().toISOString(),
      };
      if (row.id) {
        const saved = take(await sb.from('content').update(values).eq('id', row.id).select().single());
        await log('content.update', saved.type, { text: saved.text, active: saved.active });
        return saved;
      }
      const saved = take(await sb.from('content').insert(values).select().single());
      await log('content.create', saved.type, { text: saved.text });
      return saved;
    },

    async addContent(rows) {
      if (!rows.length) return 0;
      const saved = take(await sb.from('content').insert(rows).select('id'));
      await log('content.bulk', rows[0].type, { count: saved.length });
      return saved.length;
    },

    async deleteContent(row) {
      take(await sb.from('content').delete().eq('id', row.id));
      await log('content.delete', row.type, { text: row.text });
    },

    async announcements() {
      return everything('announcements', (q) => q.order('created_at', { ascending: false }));
    },

    async saveAnnouncement(row) {
      const values = { title: row.title, body: row.body, level: row.level, audience: row.audience, active: row.active };
      if (row.id) {
        const saved = take(await sb.from('announcements').update(values).eq('id', row.id).select().single());
        await log('announcement.update', saved.title, { level: saved.level, audience: saved.audience, active: saved.active });
        return saved;
      }
      const saved = take(await sb.from('announcements').insert(values).select().single());
      await log('announcement.create', saved.title, { level: saved.level, audience: saved.audience });
      return saved;
    },

    async deleteAnnouncement(row) {
      take(await sb.from('announcements').delete().eq('id', row.id));
      await log('announcement.delete', row.title);
    },

    async audit(f = {}) {
      const { skip, limit } = span(f);
      let q = sb.from('admin_audit').select('*', { count: 'exact' });
      if (f.q) q = q.or(`target.ilike.${like(f.q)},action.ilike.${like(f.q)},admin_email.ilike.${like(f.q)}`);
      if (f.action) q = q.eq('action', f.action);
      if (f.admin) q = q.eq('admin_email', f.admin);
      if (f.from) q = q.gte('created_at', dayStart(f.from));
      if (f.to) q = q.lt('created_at', dayEnd(f.to));
      const page = await q.order('created_at', { ascending: false }).range(skip, skip + limit - 1);
      if (page.error && page.error.code === 'PGRST103') return { rows: [], total: 0 };
      return { rows: take(page) || [], total: page.count || 0 };
    },

    async config() {
      const rows = take(await sb.from('app_config').select('key, value')) || [];
      const found = Object.fromEntries(rows.map((row) => [row.key, row.value || {}]));
      return {
        maintenance: { on: false, message: '', ...found.maintenance },
        min_version: { value: '1.0.0', ...found.min_version },
        support: { email: '', hours: '', ...found.support },
        features: { ...found.features },
      };
    },

    async saveConfig(key, value) {
      take(await sb.from('app_config').upsert({ key, value, updated_at: new Date().toISOString() }).select('key'));
      await log('config.update', key, value);
      return value;
    },

    async admins() {
      const rows = take(await sb.rpc('admin_users', {
        search: '', f_status: '', f_role: 'admin', f_paired: '', f_platform: '', f_seen: '', since: null, until: null, sort: 'email', max_rows: 200, skip: 0,
      }));
      return rows || [];
    },
  };

  sb.auth.onAuthStateChange((event) => {
    if (event === 'SIGNED_OUT' && me) location.reload();
  });

  return api;
}
