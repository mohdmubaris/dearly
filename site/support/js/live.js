import { HELP_ARTICLES } from '../../manage/js/seed.js';
import { sortArticles } from './articles.js';
import { CATEGORIES, LIMITS } from './labels.js';
import { browserLabel, emptyNotices } from './util.js';

const AUTH_KEY = 'dearly-support-auth';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TICKET_COLUMNS = 'id, subject, category, status, source, created_at, updated_at';
const MESSAGE_COLUMNS = 'id, ticket_id, from_admin, internal, body, attachments, created_at';
const SIGNED_OUT = 'Sign in to continue.';

function friendly(error) {
  const message = String((error && error.message) || '');
  const code = String((error && (error.code || error.status)) || '');
  if (/invalid login credentials/i.test(message)) return 'That email and password do not match.';
  if (/email not confirmed/i.test(message)) return 'Confirm your email first, using the link we sent when you joined.';
  if (/rate limit|too many/i.test(message) || code === '429') return 'Too many tries. Wait a minute, then try again.';
  if (/failed to fetch|networkerror|load failed|network request failed/i.test(message)) return 'No connection. Check your network and try again.';
  if (/jwt|refresh token|session/i.test(message)) return 'You were signed out. Sign in again to continue.';
  if (code === '42501' || /row-level security|permission denied|not allowed/i.test(message)) return 'This account cannot do that.';
  return 'Something went wrong. Please try again.';
}

function take({ data, error }) {
  if (error) throw new Error(friendly(error));
  return data;
}

async function attempt(task, fallback) {
  try {
    return await task();
  } catch (error) {
    return fallback;
  }
}

export async function createLive(settings) {
  const { createClient } = await import(settings.supabaseModule);
  const sb = createClient(settings.supabaseUrl, settings.supabaseKey, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false, storageKey: AUTH_KEY },
  });
  let me = null;

  async function toUser(raw) {
    if (!raw) return null;
    const meta = raw.user_metadata || {};
    const profile = await attempt(async () => take(await sb.from('profiles').select('display_name').eq('id', raw.id).maybeSingle()), null);
    return {
      id: raw.id,
      email: raw.email || '',
      name: (profile && profile.display_name) || meta.display_name || meta.name || '',
    };
  }

  const need = () => {
    if (!me) throw new Error(SIGNED_OUT);
    return me;
  };

  return {
    mode: 'live',

    async session() {
      const { data, error } = await sb.auth.getSession();
      const raw = !error && data && data.session ? data.session.user : null;
      me = await toUser(raw);
      return me;
    },

    onAuth(fn) {
      const { data } = sb.auth.onAuthStateChange((event, session) => {
        setTimeout(async () => {
          const raw = session && session.user ? session.user : null;
          if ((raw ? raw.id : '') === (me ? me.id : '')) return;
          me = await toUser(raw);
          fn(me);
        }, 0);
      });
      return () => data.subscription.unsubscribe();
    },

    async signIn(email, password) {
      const { data, error } = await sb.auth.signInWithPassword({ email: String(email || '').trim(), password: String(password || '') });
      if (error) throw new Error(friendly(error));
      me = await toUser(data.user);
      return me;
    },

    async signOut() {
      const { error } = await sb.auth.signOut();
      if (error) await sb.auth.signOut({ scope: 'local' });
      me = null;
      return null;
    },

    async articles() {
      return attempt(async () => {
        const rows = take(await sb
          .from('help_articles')
          .select('id, title, body, category, sort_order, published')
          .eq('published', true)
          .order('sort_order', { ascending: true })
          .order('id', { ascending: true })
          .limit(500));
        return sortArticles(rows);
      }, sortArticles(HELP_ARTICLES));
    },

    async notices() {
      const out = emptyNotices();
      const rows = await attempt(async () => take(await sb.from('app_config').select('key, value').in('key', ['support', 'maintenance'])), []);
      rows.forEach((row) => {
        const value = row && row.value && typeof row.value === 'object' ? row.value : {};
        if (row.key === 'support') out.support = { email: String(value.email || ''), hours: String(value.hours || '') };
        if (row.key === 'maintenance') out.maintenance = { on: value.on === true, message: String(value.message || '') };
      });
      if (!me) return out;
      const couple = await attempt(async () => take(await sb.rpc('my_couple')), null);
      const paired = Boolean(couple && Array.isArray(couple.members) && couple.members.length > 1);
      const news = await attempt(async () => take(await sb
        .from('announcements')
        .select('id, title, body, level, audience, created_at')
        .eq('active', true)
        .order('created_at', { ascending: false })
        .limit(12)), []);
      out.announcements = news.filter((row) => row.audience === 'all' || (row.audience === 'paired') === paired).slice(0, 3);
      return out;
    },

    async tickets() {
      const user = need();
      return take(await sb
        .from('support_tickets')
        .select(TICKET_COLUMNS)
        .eq('user_id', user.id)
        .order('updated_at', { ascending: false })
        .limit(200));
    },

    async ticket(id) {
      const user = need();
      if (!UUID.test(String(id || ''))) return null;
      const ticket = take(await sb.from('support_tickets').select(TICKET_COLUMNS).eq('id', id).eq('user_id', user.id).maybeSingle());
      if (!ticket) return null;
      const messages = take(await sb
        .from('support_messages')
        .select(MESSAGE_COLUMNS)
        .eq('ticket_id', id)
        .eq('internal', false)
        .order('created_at', { ascending: true })
        .limit(1000));
      return { ticket, messages: messages.filter((message) => !message.internal) };
    },

    async createTicket({ category, subject, body }) {
      const user = need();
      const title = String(subject || '').trim().slice(0, LIMITS.subject);
      const text = String(body || '').trim().slice(0, LIMITS.message);
      if (!title || !text) throw new Error('Add a subject and a message.');
      const ticket = take(await sb
        .from('support_tickets')
        .insert({
          subject: title,
          category: CATEGORIES.includes(category) ? category : 'Question',
          email: user.email,
          device: `Web · ${browserLabel()}`,
          source: 'web',
        })
        .select(TICKET_COLUMNS)
        .single());
      try {
        take(await sb.from('support_messages').insert({ ticket_id: ticket.id, body: text }).select(MESSAGE_COLUMNS).single());
        return { ticket, sent: true };
      } catch (error) {
        return { ticket, sent: false, reason: error.message };
      }
    },

    async reply(id, body) {
      need();
      const text = String(body || '').trim().slice(0, LIMITS.message);
      if (!text) throw new Error('Write a message first.');
      return take(await sb.from('support_messages').insert({ ticket_id: id, body: text }).select(MESSAGE_COLUMNS).single());
    },

    async setStatus(id, status) {
      const user = need();
      if (!['open', 'resolved'].includes(status)) throw new Error('That change is not allowed.');
      return take(await sb
        .from('support_tickets')
        .update({ status, updated_at: new Date().toISOString() })
        .eq('id', id)
        .eq('user_id', user.id)
        .select(TICKET_COLUMNS)
        .single());
    },

    watch({ ticketId = '' } = {}, fn) {
      if (!me) return () => {};
      const tag = Math.random().toString(36).slice(2, 8);
      let channel = sb
        .channel(`support-${me.id}-${tag}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'support_tickets', filter: `user_id=eq.${me.id}` }, (payload) => fn('tickets', payload.new || payload.old));
      if (ticketId && UUID.test(ticketId)) {
        channel = channel.on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'support_messages', filter: `ticket_id=eq.${ticketId}` }, (payload) => {
          if (payload.new && !payload.new.internal) fn('messages', payload.new);
        });
      }
      channel.subscribe();
      return () => {
        sb.removeChannel(channel);
      };
    },
  };
}
