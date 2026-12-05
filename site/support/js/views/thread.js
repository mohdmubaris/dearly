import { html, paint, on, fmtDate, fmtTime, dayKey, dayLabel, plural, debounce } from '../../../manage/js/util.js';
import { toast, withBusy, errorState } from '../../../manage/js/ui.js';
import { icon } from '../icons.js';
import { CATEGORY_ICON, STATUS_LABEL, STATUS_TONE, NOTE_TONE, NOTE_ICON, STATUS_NOTE, LIMITS } from '../labels.js';
import { href } from '../router.js';
import { markSeen, shortRef, scrollMode } from '../util.js';
import { signInCard } from './signin.js';

const MAC = /Mac|iPhone|iPad/.test(navigator.userAgent);

const skeleton = () => html`
  <h1 class="sr-only" tabindex="-1" data-title>Loading your request</h1>
  <div aria-hidden="true">
    <div class="thread-head glass-strong">
      <div class="sk-row" style="padding:0">
        <span class="skeleton round"></span>
        <div class="sk-lines">
          <span class="skeleton" style="width:62%;height:22px"></span>
          <span class="skeleton" style="width:38%"></span>
        </div>
      </div>
      <span class="skeleton" style="height:48px;margin-top:18px;border-radius:16px"></span>
    </div>
    <div class="convo glass-strong">
      <div class="msgs sk-thread">
        <span class="skeleton sk-bubble"></span>
        <span class="skeleton sk-bubble right"></span>
        <span class="skeleton sk-bubble"></span>
      </div>
    </div>
  </div>`;

const fit = (box) => {
  box.style.height = 'auto';
  box.style.height = `${Math.min(box.scrollHeight + 2, 220)}px`;
};

const stateOf = (ticket) => (STATUS_LABEL[ticket.status] ? ticket.status : 'open');

export function mountThread(root, ctx, route) {
  const id = String(route.id || '');
  let alive = true;
  let ticket = null;
  let lastDay = '';
  let loadNo = 0;
  let unwatch = null;
  const known = new Set();

  paint(root, html`
    <div class="page narrow">
      <a class="back" href="${href.requests()}">${icon('arrow-left', 16)}My requests</a>
      <div data-body></div>
    </div>`);

  const body = root.querySelector('[data-body]');

  if (!ctx.user) {
    paint(body, html`
      <header class="page-head">
        <div>
          <h1 class="page-title display" tabindex="-1" data-title>Your request</h1>
          <p class="page-sub">Sign in to read and reply.</p>
        </div>
      </header>`);
    body.append(signInCard(ctx, { title: 'Sign in to see this request' }));
    return {
      destroy() {
        alive = false;
      },
    };
  }

  function swap(content) {
    const active = document.activeElement;
    const moveFocus = Boolean(active && active.matches && active.matches('[data-title]') && body.contains(active));
    paint(body, content);
    if (moveFocus) {
      const title = body.querySelector('[data-title]');
      if (title) title.focus({ preventScroll: true });
    }
  }

  function messageItem(message, fresh) {
    const mine = !message.from_admin;
    const who = mine ? 'You' : 'Dearly team';
    const time = fmtTime(message.created_at);
    const files = Array.isArray(message.attachments) ? message.attachments.length : 0;
    return html`
      <div class="msg ${mine ? 'mine' : 'team'}${fresh ? ' fresh' : ''}" data-msg="${message.id}">
        ${mine ? '' : html`<span class="mini-mark" aria-hidden="true"></span>`}
        <div class="msg-col">
          <div class="msg-bubble">
            <span class="sr-only">${who}, ${time}: </span>
            <p class="msg-body">${message.body}</p>
            ${files ? html`<p class="msg-files">${icon('paperclip', 14)}${plural(files, 'attachment', 'attachments')}, open the app to see</p>` : ''}
          </div>
          <span class="msg-cap" aria-hidden="true">${who} · ${time}</span>
        </div>
      </div>`;
  }

  function withDay(message, fresh) {
    const key = dayKey(message.created_at);
    const separator = key !== lastDay ? html`<div class="day-sep">${dayLabel(message.created_at)}</div>` : '';
    lastDay = key;
    known.add(message.id);
    return html`${separator}${messageItem(message, fresh)}`;
  }

  function note() {
    const state = stateOf(ticket);
    let action = '';
    if (state === 'open' || state === 'pending') action = html`<button type="button" class="btn btn-soft btn-sm" data-set="resolved">${icon('check', 15)}Mark as solved</button>`;
    if (state === 'resolved') action = html`<button type="button" class="btn btn-soft btn-sm" data-set="open">${icon('refresh', 15)}Reopen</button>`;
    if (state === 'closed') action = html`<a class="btn btn-soft btn-sm" href="${href.contact()}">${icon('plus', 15)}New request</a>`;
    return html`
      <div class="status-note ${NOTE_TONE[state]}">
        ${icon(NOTE_ICON[state], 18)}
        <p>${STATUS_NOTE[state]}</p>
        ${action}
      </div>`;
  }

  const hint = () => (ticket.status === 'resolved' ? 'Replying opens this request again.' : 'Please do not share passwords.');

  function composer() {
    if (ticket.status === 'closed') return '';
    return html`
      <form class="composer" novalidate data-reply>
        <label class="sr-only" for="reply-box">Your reply</label>
        <div class="composer-row">
          <textarea class="textarea" id="reply-box" name="body" rows="1" maxlength="${LIMITS.message}" placeholder="Write a reply" aria-describedby="reply-hint"></textarea>
          <button type="submit" class="btn btn-primary">${icon('send', 17)}<span class="send-label">Send</span></button>
        </div>
        <p class="composer-hint" id="reply-hint"><span data-hint>${hint()}</span><span class="key-hint">${MAC ? 'Cmd' : 'Ctrl'} + Enter to send</span></p>
      </form>`;
  }

  function add(message) {
    if (!message || message.internal || known.has(message.id)) return;
    const list = body.querySelector('[data-msgs]');
    if (!list) return;
    const empty = list.querySelector('.msgs-empty');
    if (empty) empty.remove();
    list.insertAdjacentHTML('beforeend', String(withDay(message, true)));
    const last = list.lastElementChild;
    if (last) last.scrollIntoView({ behavior: scrollMode(), block: 'nearest' });
  }

  function wireComposer() {
    const form = body.querySelector('[data-reply]');
    if (!form || form.dataset.wired) return;
    form.dataset.wired = 'yes';
    const box = form.elements.body;
    const send = form.querySelector('[type="submit"]');
    box.value = ctx.drafts.get(id) || '';
    fit(box);

    box.addEventListener('input', () => {
      fit(box);
      if (box.value) ctx.drafts.set(id, box.value);
      else ctx.drafts.delete(id);
    });

    box.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' && (event.ctrlKey || event.metaKey)) {
        event.preventDefault();
        form.requestSubmit();
      }
    });

    form.addEventListener('submit', async (event) => {
      event.preventDefault();
      if (send.disabled) return;
      const text = box.value.trim();
      if (!text) {
        toast('Write a message first.', 'info');
        box.focus();
        return;
      }
      box.readOnly = true;
      try {
        const message = await withBusy(send, () => ctx.data.reply(id, text));
        box.value = '';
        ctx.drafts.delete(id);
        fit(box);
        add(message);
        ticket = { ...ticket, status: 'open', updated_at: (message && message.created_at) || new Date().toISOString() };
        applyTicket();
        markSeen(ticket.id, ticket.updated_at);
        ctx.refreshCount();
      } catch (error) {
        toast(error.message || 'Your message did not send. Please try again.', 'bad');
      } finally {
        box.readOnly = false;
        if (box.isConnected) box.focus({ preventScroll: true });
      }
    });
  }

  function applyTicket() {
    const state = stateOf(ticket);
    const badgeNode = body.querySelector('[data-badge]');
    if (badgeNode) {
      badgeNode.className = `badge ${STATUS_TONE[state] || ''}`.trim();
      badgeNode.textContent = STATUS_LABEL[state];
    }
    const noteHost = body.querySelector('[data-note]');
    if (noteHost && noteHost.dataset.state !== state) {
      paint(noteHost, note());
      noteHost.dataset.state = state;
    }
    const host = body.querySelector('[data-composer]');
    if (host) {
      const form = host.querySelector('[data-reply]');
      if (state === 'closed' && form) paint(host, '');
      else if (state !== 'closed' && !form) {
        paint(host, composer());
        wireComposer();
      } else if (form) {
        form.querySelector('[data-hint]').textContent = hint();
      }
    }
    document.title = `${ticket.subject || 'Request'} · Dearly`;
  }

  function renderAll(messages) {
    lastDay = '';
    known.clear();
    const state = stateOf(ticket);
    swap(html`
      <section class="thread-head glass-strong" aria-labelledby="thread-title">
        <div class="thread-top">
          <span class="req-icon">${icon(CATEGORY_ICON[ticket.category] || 'message', 20)}</span>
          <div class="thread-text">
            <h1 class="thread-title" id="thread-title" tabindex="-1" data-title>${ticket.subject || 'No subject'}</h1>
            <p class="thread-meta">
              <span>${ticket.category || 'Question'}</span>
              <span aria-hidden="true">·</span>
              <span>Started ${fmtDate(ticket.created_at)}</span>
              <span aria-hidden="true">·</span>
              <span>Ref ${shortRef(ticket.id)}</span>
            </p>
          </div>
          <span class="badge ${STATUS_TONE[state] || ''}" data-badge>${STATUS_LABEL[state]}</span>
        </div>
        <div data-note data-state="${state}">${note()}</div>
      </section>
      <section class="convo glass-strong" aria-labelledby="convo-title">
        <h2 class="sr-only" id="convo-title">Conversation</h2>
        <div class="msgs" role="log" aria-live="polite" aria-relevant="additions" data-msgs>
          ${messages.length ? messages.map((message) => withDay(message, false)) : html`<p class="msgs-empty">No messages yet.</p>`}
        </div>
        <div data-composer>${composer()}</div>
      </section>`);
    wireComposer();
    document.title = `${ticket.subject || 'Request'} · Dearly`;
  }

  function notFound() {
    swap(html`
      <div class="glass-strong card">
        <div class="empty">
          <span class="empty-icon">${icon('search', 24)}</span>
          <h1 class="empty-title" tabindex="-1" data-title>Request not found</h1>
          <p class="empty-text">It may have been removed, or it belongs to another account.</p>
          <a class="btn btn-soft btn-sm" href="${href.requests()}">Back to my requests</a>
        </div>
      </div>`);
  }

  function failed(message) {
    swap(html`
      <h1 class="sr-only" tabindex="-1" data-title>Your request</h1>
      <div class="glass-strong card">${errorState(message || 'Something went wrong. Please try again.')}</div>`);
  }

  async function load(quiet = false) {
    loadNo += 1;
    const mine = loadNo;
    try {
      const result = await ctx.data.ticket(id);
      if (!alive || mine !== loadNo) return;
      if (!result) {
        if (!quiet || !ticket) notFound();
        return;
      }
      const first = !ticket || !body.querySelector('[data-msgs]');
      ticket = result.ticket;
      const messages = (result.messages || []).filter((message) => !message.internal);
      if (first) {
        renderAll(messages);
      } else {
        applyTicket();
        messages.forEach(add);
      }
      markSeen(ticket.id, ticket.updated_at);
      ctx.refreshCount();
    } catch (error) {
      if (!alive || mine !== loadNo) return;
      if (quiet && ticket) return;
      failed(error.message);
    }
  }

  on(body, 'click', '[data-retry]', () => {
    paint(body, skeleton());
    load();
  });

  on(body, 'click', '[data-set]', async (event, button) => {
    const next = button.dataset.set;
    try {
      const updated = await withBusy(button, () => ctx.data.setStatus(id, next));
      ticket = { ...ticket, ...(updated || {}), status: next };
      applyTicket();
      markSeen(ticket.id, ticket.updated_at);
      ctx.refreshCount();
      toast(next === 'resolved' ? 'Marked as solved' : 'Request reopened', 'ok');
      const again = body.querySelector('[data-note] .btn');
      if (again) again.focus({ preventScroll: true });
    } catch (error) {
      toast(error.message || 'That did not work. Please try again.', 'bad');
    }
  });

  paint(body, skeleton());
  unwatch = ctx.data.watch({ ticketId: id }, debounce(() => load(true), 350));
  load();

  return {
    destroy() {
      alive = false;
      if (unwatch) unwatch();
    },
  };
}
