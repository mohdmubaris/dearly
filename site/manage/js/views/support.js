import { api } from '../data.js';
import { html, raw, paint, on, fmtNum, fmtDate, fmtDateTime, fmtTime, ago, plural, initials, dayKey, dayLabel, now, stamp, debounce, firstName, clip, readStore, writeStore } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, link, linkWith } from '../router.js';
import { pageHead, createFilters, toast, withBusy, avatar, badge, emptyState, errorState, pager, selectBox, showMenu } from '../ui.js';
import { TICKET_STATUS, TICKET_STATUS_LABEL, TICKET_STATUS_TONE, TICKET_STATUS_HINT, PRIORITIES, PRIORITY_LABEL, PRIORITY_TONE, CATEGORIES, SOURCES, SAVED_REPLIES } from '../labels.js';

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search by subject or email' },
  { key: 'priority', label: 'Priority', options: [['', 'All'], ...PRIORITIES] },
  { key: 'category', label: 'Category', options: [['', 'All'], ...CATEGORIES.map((name) => [name, name])] },
  { key: 'source', label: 'Source', options: [['', 'All'], ...SOURCES] },
  { key: 'from', type: 'date', label: 'Opened from' },
  { key: 'to', type: 'date', label: 'Opened to' },
];

const LIST_KEYS = ['q', 'status', 'priority', 'category', 'source', 'from', 'to', 'page'];
const PAGE_SIZE = 30;
const SEEN_KEY = 'dearly-manage-seen';
const HOUR = 3600000;

const listKey = (params) => LIST_KEYS.map((key) => params.get(key) || '').join('|');

const query = (params) => ({
  q: params.get('q') || '',
  status: params.get('status') || '',
  priority: params.get('priority') || '',
  category: params.get('category') || '',
  source: params.get('source') || '',
  from: params.get('from') || '',
  to: params.get('to') || '',
});

function seenStore() {
  if (api.demo) {
    const memory = {};
    const floor = now() - 20 * HOUR;
    return {
      get: (id) => Math.max(memory[id] || 0, floor),
      set: (id, at) => {
        memory[id] = at;
      },
    };
  }
  const saved = readStore(SEEN_KEY, {});
  return {
    get: (id) => saved[id] || 0,
    set: (id, at) => {
      saved[id] = at;
      const keys = Object.keys(saved);
      if (keys.length > 600) {
        keys.sort((a, b) => saved[a] - saved[b]).slice(0, keys.length - 500).forEach((key) => delete saved[key]);
      }
      writeStore(SEEN_KEY, saved);
    },
  };
}

export function mount(host, ctx) {
  let params = route().params;
  let alive = true;
  let active = 0;
  let rows = [];
  let total = 0;
  let counts = { all: 0, open: 0, pending: 0, resolved: 0, closed: 0 };
  let listTicket = 0;
  let listLoaded = false;
  let openId = '';
  let thread = null;
  let threadTicket = 0;
  const drafts = new Map();
  const seen = seenStore();

  host.classList.add('support-view');
  paint(host, html`
    ${pageHead({
      title: 'Support',
      sub: 'Requests from the app and the support portal.',
      actions: api.demo ? '' : html`<span class="live-pill" title="New messages appear on their own">${icon('activity', 14)}Live</span>`,
    })}
    <nav class="tabs" aria-label="Filter by status"></nav>
    <div data-slot="filters"></div>
    <div class="inbox" data-open="false">
      <section class="inbox-list card glass-strong" aria-label="Requests">
        <ul class="tickets"></ul>
        <div class="inbox-state" hidden></div>
        <footer class="table-foot" hidden></footer>
      </section>
      <section class="inbox-thread card glass-strong" aria-label="Conversation"></section>
    </div>`);

  const tabs = host.querySelector('.tabs');
  const inbox = host.querySelector('.inbox');
  const list = host.querySelector('.tickets');
  const listState = host.querySelector('.inbox-state');
  const listFoot = host.querySelector('.inbox-list .table-foot');
  const pane = host.querySelector('.inbox-thread');

  const filters = createFilters({
    fields: FIELDS,
    label: 'Filter requests',
    onChange: (changes, { typing }) => patch({ ...changes, page: '' }, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const isUnread = (ticket) => ticket.status === 'open' && stamp(ticket.updated_at) > seen.get(ticket.id);

  function fit() {
    const top = inbox.getBoundingClientRect().top + window.scrollY;
    inbox.style.setProperty('--inbox-top', `${Math.round(top)}px`);
  }

  const watcher = new ResizeObserver(fit);
  watcher.observe(filters.node);
  window.addEventListener('resize', fit);

  function renderTabs() {
    const current = params.get('status') || '';
    const entries = [['', 'All', counts.all], ...TICKET_STATUS.map(([key, label]) => [key, label, counts[key] || 0])];
    paint(tabs, entries.map(([key, label, count]) => html`
      <a class="tab" href="${linkWith({ status: key, page: '' })}" ${current === key ? raw('aria-current="true"') : ''} title="${key ? TICKET_STATUS_HINT[key] : 'Every request'}">
        ${label}<span class="tab-count">${listLoaded ? fmtNum(count) : ''}</span>
      </a>`));
  }

  const ticketItem = (ticket) => html`
    <li>
      <a class="ticket ${ticket.id === openId ? 'is-open' : ''} ${isUnread(ticket) ? 'is-unread' : ''}" href="${linkWith({ ticket: ticket.id })}" ${ticket.id === openId ? raw('aria-current="true"') : ''}>
        <span class="ticket-top">
          <span class="ticket-subject">${isUnread(ticket) ? html`<i class="unread-dot" aria-hidden="true"></i><span class="sr-only">Unread. </span>` : ''}${ticket.subject || 'No subject'}</span>
          <span class="ticket-time" title="${fmtDateTime(ticket.updated_at)}">${ago(ticket.updated_at)}</span>
        </span>
        <span class="ticket-from">${ticket.email}</span>
        <span class="ticket-tags">
          ${badge(TICKET_STATUS_LABEL[ticket.status] || ticket.status, TICKET_STATUS_TONE[ticket.status])}
          ${ticket.priority === 'high' || ticket.priority === 'urgent' ? badge(PRIORITY_LABEL[ticket.priority], PRIORITY_TONE[ticket.priority]) : ''}
          <span class="tag">${ticket.category}</span>
          <span class="tag">${ticket.source === 'web' ? 'Web' : 'App'}</span>
        </span>
      </a>
    </li>`;

  function renderList() {
    const page = Math.max(1, Number(params.get('page')) || 1);
    if (!rows.length) {
      list.hidden = true;
      listFoot.hidden = true;
      listState.hidden = false;
      paint(listState, emptyState({
        glyph: 'inbox',
        title: active || params.get('status') ? 'No requests match these filters' : 'No requests yet',
        text: active || params.get('status') ? 'Try another status tab or clear the filters.' : 'New requests from the app and the portal land here.',
        action: active || params.get('status') ? html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>` : '',
      }));
      return;
    }
    list.hidden = false;
    listState.hidden = true;
    paint(list, rows.map(ticketItem));
    listFoot.hidden = total <= PAGE_SIZE;
    paint(listFoot, pager({ page, size: PAGE_SIZE, total, sizes: [] }));
  }

  async function loadList({ quiet = false } = {}) {
    listTicket += 1;
    const mine = listTicket;
    const page = Math.max(1, Number(params.get('page')) || 1);
    if (quiet && listLoaded) {
      inbox.classList.add('is-stale');
    } else {
      list.hidden = false;
      listState.hidden = true;
      listFoot.hidden = true;
      paint(list, Array.from({ length: 7 }, () => html`
        <li class="ticket skeleton-item" aria-hidden="true">
          <span class="skeleton" style="width:72%;height:14px"></span>
          <span class="skeleton" style="width:48%;height:12px"></span>
          <span class="skeleton" style="width:60%;height:20px"></span>
        </li>`));
    }
    try {
      const result = await api.tickets({ ...query(params), limit: PAGE_SIZE, skip: (page - 1) * PAGE_SIZE });
      if (!alive || mine !== listTicket) return;
      if (!result.rows.length && page > 1) {
        patch({ page: '' }, { replace: true });
        return;
      }
      rows = result.rows;
      total = result.total;
      counts = result.counts;
      listLoaded = true;
      inbox.classList.remove('is-stale');
      renderTabs();
      renderList();
      filters.setCount(active || params.get('status') ? plural(total, 'request matches', 'requests match') : plural(total, 'request', 'requests'));
      ctx.setSupportCount(counts.open);
    } catch (error) {
      if (!alive || mine !== listTicket) return;
      inbox.classList.remove('is-stale');
      rows = [];
      total = 0;
      list.hidden = true;
      listFoot.hidden = true;
      listState.hidden = false;
      filters.setCount('');
      paint(listState, errorState(error.message || 'Something went wrong'));
    }
  }

  const bubble = (message, who) => {
    const kind = message.internal ? 'note' : message.from_admin ? 'support' : 'customer';
    const name = message.internal ? 'Internal note' : message.from_admin ? 'Dearly support' : who;
    const files = Array.isArray(message.attachments) ? message.attachments.length : 0;
    return html`
      <div class="msg ${kind}">
        <div class="msg-bubble">
          <p class="msg-who">${message.internal ? icon('lock', 13) : ''}<span>${name}</span>${message.internal ? html`<em>Only admins see this</em>` : ''}</p>
          <p class="msg-body">${message.body}</p>
          ${files ? html`<p class="msg-files">${icon('link', 13)}${plural(files, 'attachment', 'attachments')}, open in the app to view</p>` : ''}
        </div>
        <span class="msg-time" title="${fmtDateTime(message.created_at)}">${fmtTime(message.created_at)}</span>
      </div>`;
  };

  function renderMessages() {
    const scroller = pane.querySelector('.thread-scroll');
    if (!scroller || !thread) return;
    const who = (thread.requester && thread.requester.display_name) || thread.ticket.email || 'Customer';
    let lastDay = '';
    const parts = [];
    thread.messages.forEach((message) => {
      const day = dayKey(message.created_at);
      if (day !== lastDay) {
        lastDay = day;
        parts.push(html`<div class="day-sep"><span>${dayLabel(message.created_at)}</span></div>`);
      }
      parts.push(bubble(message, who));
    });
    paint(scroller, parts.length ? parts : html`<p class="muted small center">No messages in this request yet.</p>`);
    scroller.scrollTop = scroller.scrollHeight;
  }

  function syncHead() {
    if (!thread) return;
    const status = pane.querySelector('select[name="status"]');
    const priority = pane.querySelector('select[name="priority"]');
    if (status && document.activeElement !== status) status.value = thread.ticket.status;
    if (priority && document.activeElement !== priority) priority.value = thread.ticket.priority;
  }

  function autosize(box) {
    box.style.height = 'auto';
    box.style.height = `${Math.min(220, Math.max(76, box.scrollHeight + 2))}px`;
  }

  function syncComposer() {
    const form = pane.querySelector('.composer');
    if (!form) return;
    const internal = form.querySelector('[data-internal]').checked;
    form.classList.toggle('is-note', internal);
    form.querySelector('[data-send-label]').textContent = internal ? 'Add note' : 'Send reply';
    form.querySelector('textarea').placeholder = internal ? 'Write a note only admins can see' : 'Write a reply as Dearly support';
  }

  function renderThread() {
    const { ticket, requester } = thread;
    const name = (requester && requester.display_name) || ticket.email;
    const draft = drafts.get(ticket.id) || { text: '', internal: false };
    paint(pane, html`
      <header class="thread-head">
        <a class="btn btn-ghost btn-icon btn-sm thread-back" href="${linkWith({ ticket: '' })}" aria-label="Back to all requests">${icon('arrow-left', 16)}</a>
        <div class="thread-title">
          <h2>${ticket.subject || 'No subject'}</h2>
          <p class="thread-meta">
            ${avatar(initials(requester && requester.display_name, ticket.email), 'sm')}
            <span class="truncate">${name}${name === ticket.email ? '' : html` · ${ticket.email}`}</span>
            ${requester && requester.status === 'suspended' ? badge('Suspended', 'bad') : ''}
          </p>
        </div>
        <div class="thread-controls">
          ${selectBox({ name: 'status', label: 'Status', options: TICKET_STATUS, value: ticket.status })}
          ${selectBox({ name: 'priority', label: 'Priority', options: PRIORITIES, value: ticket.priority })}
        </div>
      </header>
      <div class="thread-info">
        <span class="tag">${ticket.category}</span>
        <span class="tag">${ticket.source === 'web' ? 'From the web' : 'From the app'}</span>
        ${ticket.device ? html`<span class="thread-device truncate" title="${ticket.device}">${ticket.device}</span>` : ''}
        <span class="thread-opened">Opened ${fmtDate(ticket.created_at)}</span>
        ${requester ? html`<a class="text-link" href="${link('/users', { open: ticket.user_id })}">View user${icon('arrow-up-right', 14)}</a>` : ''}
      </div>
      <div class="thread-scroll" tabindex="0" role="log" aria-label="Messages"></div>
      <form class="composer ${draft.internal ? 'is-note' : ''}" novalidate>
        <label class="sr-only" for="reply-box">Your message</label>
        <textarea id="reply-box" class="textarea" rows="3" placeholder="Write a reply as Dearly support">${draft.text}</textarea>
        <div class="composer-bar">
          <button type="button" class="btn btn-ghost btn-sm" data-saved aria-haspopup="menu" aria-expanded="false">${icon('bookmark', 15)}Saved replies</button>
          <label class="switch compact">
            <input type="checkbox" role="switch" data-internal ${draft.internal ? raw('checked') : ''}>
            <span class="switch-track" aria-hidden="true"></span>
            <span class="switch-text"><strong>Internal note</strong></span>
          </label>
          <span class="composer-hint">Ctrl + Enter sends</span>
          <button type="submit" class="btn btn-primary btn-sm">${icon('send', 15)}<span data-send-label>Send reply</span></button>
        </div>
      </form>`);
    syncComposer();
    renderMessages();
    autosize(pane.querySelector('textarea'));
  }

  function renderPlaceholder() {
    paint(pane, html`
      <div class="thread-empty">
        ${emptyState({ glyph: 'message', title: 'Pick a request', text: 'Choose a conversation from the list to read it and reply.' })}
      </div>`);
  }

  async function loadThread({ quiet = false } = {}) {
    threadTicket += 1;
    const mine = threadTicket;
    const id = openId;
    if (!quiet) {
      thread = null;
      paint(pane, html`
        <header class="thread-head">
          <a class="btn btn-ghost btn-icon btn-sm thread-back" href="${linkWith({ ticket: '' })}" aria-label="Back to all requests">${icon('arrow-left', 16)}</a>
          <div class="thread-title"><span class="skeleton" style="width:60%;height:18px"></span><span class="skeleton" style="width:40%;height:12px;margin-top:10px"></span></div>
        </header>
        <div class="thread-scroll" aria-busy="true">
          <span class="skeleton block" style="width:62%;height:64px"></span>
          <span class="skeleton block" style="width:54%;height:84px;margin-left:auto;margin-top:16px"></span>
          <span class="skeleton block" style="width:48%;height:52px;margin-top:16px"></span>
        </div>`);
    }
    try {
      const result = await api.ticket(id);
      if (!alive || mine !== threadTicket || id !== openId) return;
      const changed = !thread || thread.messages.length !== result.messages.length
        || (result.messages.length && thread.messages[thread.messages.length - 1].id !== result.messages[result.messages.length - 1].id);
      const first = !thread;
      thread = result;
      seen.set(id, Math.max(now(), stamp(result.ticket.updated_at)) + 1000);
      if (first) renderThread();
      else {
        if (changed) renderMessages();
        syncHead();
      }
      if (listLoaded) renderList();
    } catch (error) {
      if (!alive || mine !== threadTicket || id !== openId) return;
      if (quiet && thread) return;
      thread = null;
      paint(pane, html`
        <header class="thread-head">
          <a class="btn btn-ghost btn-icon btn-sm thread-back" href="${linkWith({ ticket: '' })}" aria-label="Back to all requests">${icon('arrow-left', 16)}</a>
          <div class="thread-title"><h2>Request</h2></div>
        </header>
        <div class="thread-empty">${errorState(error.message || 'Something went wrong')}</div>`);
    }
  }

  function syncThread() {
    const id = params.get('ticket') || '';
    if (id === openId) return;
    openId = id;
    thread = null;
    inbox.dataset.open = String(Boolean(id));
    host.classList.toggle('has-open', Boolean(id));
    if (listLoaded) renderList();
    if (id) loadThread();
    else renderPlaceholder();
    fit();
  }

  function saveDraft() {
    const form = pane.querySelector('.composer');
    if (!form || !openId) return;
    drafts.set(openId, { text: form.querySelector('textarea').value, internal: form.querySelector('[data-internal]').checked });
  }

  function insertSaved(text) {
    const box = pane.querySelector('.composer textarea');
    if (!box || !thread) return;
    const name = firstName(thread.requester && thread.requester.display_name) || 'there';
    const value = text.replace('{name}', name);
    const start = box.selectionStart ?? box.value.length;
    const end = box.selectionEnd ?? start;
    const before = box.value.slice(0, start);
    const glue = before && !before.endsWith('\n') ? '\n\n' : '';
    box.value = `${before}${glue}${value}${box.value.slice(end)}`;
    const caret = before.length + glue.length + value.length;
    box.focus();
    box.setSelectionRange(caret, caret);
    autosize(box);
    saveDraft();
  }

  async function send() {
    const form = pane.querySelector('.composer');
    if (!form || !thread) return;
    const box = form.querySelector('textarea');
    const text = box.value.trim();
    if (!text) {
      box.focus();
      return;
    }
    const internal = form.querySelector('[data-internal]').checked;
    const id = openId;
    await withBusy(form.querySelector('[type="submit"]'), async () => {
      try {
        const message = await api.reply(id, text, internal);
        if (!alive || id !== openId || !thread) return;
        thread.messages.push(message);
        if (!internal) thread.ticket.status = 'pending';
        thread.ticket.updated_at = message.created_at;
        seen.set(id, stamp(message.created_at) + 2000);
        box.value = '';
        drafts.delete(id);
        autosize(box);
        renderMessages();
        syncHead();
        toast(internal ? 'Note added' : 'Reply sent');
        loadList({ quiet: true });
        ctx.refresh();
      } catch (error) {
        toast(error.message || 'The message was not sent', 'bad');
      }
    });
  }

  async function change(select) {
    if (!thread) return;
    const field = select.name;
    const previous = thread.ticket[field];
    const id = openId;
    select.disabled = true;
    try {
      const updated = await api.updateTicket(id, { [field]: select.value });
      if (alive && id === openId && thread) {
        thread.ticket = { ...thread.ticket, ...updated };
        seen.set(id, Math.max(now(), stamp(thread.ticket.updated_at)) + 1000);
      }
      const label = field === 'status' ? TICKET_STATUS_LABEL[select.value] : PRIORITY_LABEL[select.value];
      toast(`${field === 'status' ? 'Status' : 'Priority'} set to ${label.toLowerCase()}`);
      loadList({ quiet: true });
      ctx.refresh();
    } catch (error) {
      select.value = previous;
      toast(error.message || 'That change was not saved', 'bad');
    } finally {
      select.disabled = false;
    }
  }

  on(pane, 'submit', '.composer', (event) => {
    event.preventDefault();
    send();
  });
  on(pane, 'keydown', '.composer textarea', (event) => {
    if (event.key === 'Enter' && (event.ctrlKey || event.metaKey)) {
      event.preventDefault();
      send();
    }
  });
  on(pane, 'input', '.composer textarea', (event, box) => {
    autosize(box);
    saveDraft();
  });
  on(pane, 'change', '[data-internal]', () => {
    syncComposer();
    saveDraft();
  });
  on(pane, 'change', '.thread-controls select', (event, select) => change(select));
  on(pane, 'click', '[data-saved]', (event, button) => {
    showMenu(button, SAVED_REPLIES.map((reply) => ({
      label: reply.title,
      hint: clip(reply.body.replace(/\s+/g, ' ').replace('Hi {name}, ', ''), 70),
      icon: 'bookmark',
      run: () => insertSaved(reply.body),
    })), { width: 340 });
  });
  on(pane, 'click', '[data-retry]', () => loadThread());
  on(listState, 'click', '[data-retry]', () => loadList());
  on(host, 'click', '[data-clear-all]', () => patch(Object.fromEntries(LIST_KEYS.map((key) => [key, '']))));
  on(listFoot, 'click', '[data-page]', (event, hit) => {
    if (!hit.disabled) patch({ page: Number(hit.dataset.page) > 1 ? hit.dataset.page : '' });
  });

  const onRemote = debounce(() => {
    if (!alive) return;
    loadList({ quiet: true });
    if (openId && thread) loadThread({ quiet: true });
    ctx.refresh();
  }, 500);
  const stopWatching = api.watchSupport(onRemote);

  function update(next) {
    const before = listKey(params);
    params = next;
    active = filters.sync(params);
    renderTabs();
    if (listKey(params) !== before) loadList();
    else if (listLoaded) renderList();
    syncThread();
  }

  active = filters.sync(params);
  renderTabs();
  renderPlaceholder();
  loadList();
  syncThread();
  fit();

  return {
    update,
    destroy() {
      alive = false;
      stopWatching();
      watcher.disconnect();
      window.removeEventListener('resize', fit);
      host.classList.remove('support-view', 'has-open');
    },
  };
}
