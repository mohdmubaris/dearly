import { html, raw, paint, on, ago, initials, debounce, fmtNum } from '../../../manage/js/util.js';
import { toast, confirmDialog, emptyState, errorState, avatar, badge } from '../../../manage/js/ui.js';
import { icon } from '../icons.js';
import { CATEGORY_ICON, STATUS_LABEL, STATUS_TONE, FILTERS, FILTER_KEYS, inFilter } from '../labels.js';
import { href } from '../router.js';
import { readSeen, isNew, forgetSeen, dropSession } from '../util.js';
import { signInCard } from './signin.js';

const EMPTY_TITLE = { open: 'No open requests', pending: 'No answered requests', solved: 'No solved requests' };

const skeleton = () => html`
  <div aria-hidden="true">
    ${[64, 48, 56].map((width) => html`
      <div class="sk-row">
        <span class="skeleton round"></span>
        <div class="sk-lines">
          <span class="skeleton" style="width:${width}%"></span>
          <span class="skeleton" style="width:${width - 26}%"></span>
        </div>
      </div>`)}
  </div>`;

const row = (ticket, fresh) => html`
  <li>
    <a class="req" href="${href.thread(ticket.id)}">
      <span class="req-icon">${icon(CATEGORY_ICON[ticket.category] || 'message', 18)}</span>
      <span class="req-main">
        <span class="req-subject">${ticket.subject || 'No subject'}</span>
        <span class="req-meta">
          <span>${ticket.category || 'Question'}</span>
          <span aria-hidden="true">·</span>
          <span>Updated ${ago(ticket.updated_at).toLowerCase()}</span>
          ${fresh ? html`<span class="new-dot">New reply</span>` : ''}
        </span>
      </span>
      <span class="req-status">
        ${badge(STATUS_LABEL[ticket.status] || 'Open', STATUS_TONE[ticket.status] ?? 'info')}
        <span class="req-go" aria-hidden="true">${icon('chevron-right', 16)}</span>
      </span>
    </a>
  </li>`;

export function mountRequests(root, ctx, route) {
  let alive = true;
  let status = FILTER_KEYS.includes(route.status) ? route.status : '';
  let tickets = null;
  let loadNo = 0;
  let unwatch = null;
  const user = ctx.user;

  paint(root, html`
    <div class="page narrow">
      <header class="page-head">
        <div>
          <h1 class="page-title display" tabindex="-1" data-title>My requests</h1>
          <p class="page-sub">Your messages with the Dearly team.</p>
        </div>
        ${user ? html`<a class="btn btn-primary" href="${href.contact()}">${icon('plus', 16)}New request</a>` : ''}
      </header>
      <div data-body></div>
    </div>`);

  const body = root.querySelector('[data-body]');

  if (!user) {
    body.append(signInCard(ctx, { title: 'Sign in to see your requests' }));
    return {
      destroy() {
        alive = false;
      },
    };
  }

  paint(body, html`
    <div class="who glass">
      ${avatar(initials(user.name, user.email))}
      <div class="who-text">
        <strong>${user.name || user.email}</strong>
        ${user.name && user.email ? html`<small>${user.email}</small>` : ''}
      </div>
      ${ctx.demo
        ? html`<button type="button" class="btn btn-ghost btn-sm" data-reset>${icon('refresh', 15)}Reset demo</button>`
        : html`<button type="button" class="btn btn-ghost btn-sm" data-signout>${icon('log-out', 15)}Sign out</button>`}
    </div>
    <nav class="tabs" aria-label="Filter requests">
      ${FILTERS.map(([key, label]) => html`
        <a class="tab" href="${href.requests(key)}" data-filter="${key}" ${key === status ? raw('aria-current="true"') : ''}>${label}<span class="tab-count" data-tab-count="${key}"></span></a>`)}
    </nav>
    <section class="req-card glass-strong" aria-label="Requests" data-list aria-busy="true">${skeleton()}</section>`);

  const list = body.querySelector('[data-list]');

  function renderCounts() {
    body.querySelectorAll('[data-tab-count]').forEach((node) => {
      const key = node.dataset.tabCount;
      node.textContent = tickets ? fmtNum(tickets.filter((ticket) => inFilter(ticket, key)).length) : '';
    });
  }

  function renderList() {
    if (!tickets) return;
    const active = document.activeElement;
    const focused = active && list.contains(active) ? active.getAttribute('href') : null;
    const seen = readSeen();
    const rows = tickets.filter((ticket) => inFilter(ticket, status));
    if (!rows.length) {
      paint(list, tickets.length
        ? emptyState({
          glyph: 'inbox',
          title: EMPTY_TITLE[status] || 'Nothing here',
          text: 'Try another filter.',
          action: html`<a class="btn btn-soft btn-sm" href="${href.requests()}">Show all requests</a>`,
        })
        : emptyState({
          glyph: 'message',
          title: 'No requests yet',
          text: 'When you send us a message, you will find it here.',
          action: html`<a class="btn btn-primary btn-sm" href="${href.contact()}">${icon('plus', 15)}New request</a>`,
        }));
      return;
    }
    paint(list, html`<ul class="req-list">${rows.map((ticket) => row(ticket, isNew(ticket, seen)))}</ul>`);
    if (focused) {
      const again = [...list.querySelectorAll('a[href]')].find((link) => link.getAttribute('href') === focused);
      if (again) again.focus({ preventScroll: true });
    }
  }

  async function load(quiet = false) {
    loadNo += 1;
    const mine = loadNo;
    if (!quiet || !tickets) {
      list.setAttribute('aria-busy', 'true');
      paint(list, skeleton());
    }
    try {
      const rows = await ctx.data.tickets();
      if (!alive || mine !== loadNo) return;
      tickets = Array.isArray(rows) ? rows : [];
      list.removeAttribute('aria-busy');
      renderCounts();
      renderList();
    } catch (error) {
      if (!alive || mine !== loadNo) return;
      list.removeAttribute('aria-busy');
      if (quiet && tickets) return;
      tickets = null;
      renderCounts();
      paint(list, errorState(error.message || 'Something went wrong. Please try again.'));
    }
  }

  on(list, 'click', '[data-retry]', () => load());

  on(body, 'click', '[data-signout]', () => ctx.signOut());

  on(body, 'click', '[data-reset]', async () => {
    const yes = await confirmDialog({
      title: 'Reset the demo?',
      body: 'This brings back the sample requests and removes the ones you added in this browser.',
      confirmLabel: 'Reset demo',
      tone: 'danger',
    });
    if (!yes || !alive) return;
    ctx.data.reset();
    forgetSeen();
    ctx.drafts.clear();
    dropSession('dearly-support-draft');
    toast('Demo reset', 'ok');
    await load();
    ctx.refreshCount();
  });

  unwatch = ctx.data.watch({}, debounce(() => load(true), 400));
  load();

  return {
    update(next) {
      const value = FILTER_KEYS.includes(next.status) ? next.status : '';
      if (value === status) return;
      status = value;
      body.querySelectorAll('[data-filter]').forEach((tab) => {
        if (tab.dataset.filter === status) tab.setAttribute('aria-current', 'true');
        else tab.removeAttribute('aria-current');
      });
      renderList();
    },
    destroy() {
      alive = false;
      if (unwatch) unwatch();
    },
  };
}
