import { api } from '../data.js';
import { html, paint, on, fmtNum, fmtDate, fmtDateTime, ago, plural, initials, toCsv, download, dayKey, now, stamp, DAY, copyText } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, link, linkWith } from '../router.js';
import { pageHead, createFilters, createTable, openLayer, confirmDialog, toast, withBusy, avatar, badge, errorState } from '../ui.js';
import { KINDS, PRIVACY_LINE } from '../labels.js';

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search by name, email or join code' },
  { key: 'state', label: 'State', options: [['', 'All'], ['paired', 'Paired'], ['waiting', 'Waiting for partner'], ['quiet', 'Quiet 30+ days']] },
  { key: 'from', type: 'date', label: 'Created from' },
  { key: 'to', type: 'date', label: 'Created to' },
  { key: 'sort', label: 'Sort', chip: false, options: [['', 'Newest'], ['oldest', 'Oldest'], ['active', 'Recently active'], ['items', 'Most items']] },
];

const COLUMNS = [
  { label: 'Members' },
  { label: 'State' },
  { label: 'Started on' },
  { label: 'Created' },
  { label: 'Items', cls: 'num' },
  { label: 'Last activity' },
];

const person = (row, index) => (row.members || [])[index] || {};

const CSV = [
  { label: 'First member', value: (row) => person(row, 0).display_name || '' },
  { label: 'First member email', value: (row) => person(row, 0).email || '' },
  { label: 'Second member', value: (row) => person(row, 1).display_name || '' },
  { label: 'Second member email', value: (row) => person(row, 1).email || '' },
  { label: 'State', value: (row) => (Number(row.member_count) === 2 ? 'paired' : 'waiting') },
  { label: 'Started on', value: (row) => row.started_on || '' },
  { label: 'Created', value: (row) => row.created_at },
  { label: 'Items', value: (row) => Number(row.items) },
  { label: 'Last activity', value: (row) => row.last_activity || '' },
  { label: 'Space ID', value: (row) => row.id },
];

const SIZES = [25, 50, 100];
const LIST_KEYS = ['q', 'state', 'from', 'to', 'sort', 'page', 'size'];

const query = (params) => ({
  q: params.get('q') || '',
  state: params.get('state') || '',
  from: params.get('from') || '',
  to: params.get('to') || '',
  sort: params.get('sort') || 'newest',
});

const paging = (params) => ({
  page: Math.max(1, Number(params.get('page')) || 1),
  size: SIZES.includes(Number(params.get('size'))) ? Number(params.get('size')) : SIZES[0],
});

const listKey = (params) => LIST_KEYS.map((key) => params.get(key) || '').join('|');
const isQuiet = (row) => !row.last_activity || stamp(row.last_activity) <= now() - 30 * DAY;
const isPaired = (row) => Number(row.member_count) === 2;
const nameOf = (member) => member.display_name || member.email || 'No name yet';
const started = (value) => (value ? fmtDate(`${value}T12:00:00`) : 'Not set');

const stateBadges = (row) => html`
  <span class="badges">
    ${isPaired(row) ? badge('Paired', 'ok') : badge('Waiting for partner', 'warn')}
    ${isQuiet(row) ? badge('Quiet', 'mute') : ''}
  </span>`;

export function mount(host, ctx) {
  let params = route().params;
  let alive = true;
  let active = 0;
  let drawer = null;
  let drawerId = '';
  let current = null;
  let detailTicket = 0;
  let pending = null;

  paint(host, html`
    ${pageHead({
      title: 'Couples',
      sub: 'Shared spaces and the people in them.',
      actions: html`<button type="button" class="btn btn-ghost btn-sm" data-export>${icon('download', 15)}Export CSV</button>`,
    })}
    <div data-slot="filters"></div>
    <div data-slot="table"></div>`);

  const filters = createFilters({
    fields: FIELDS,
    label: 'Filter couples',
    onChange: (changes, { typing }) => patch({ ...changes, page: '' }, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const rowHtml = (row) => {
    const members = row.members || [];
    return html`
      <tr data-id="${row.id}">
        <td class="cell-main">
          <a class="person" href="${linkWith({ open: row.id })}">
            <span class="avatar-pair">${members.length ? members.slice(0, 2).map((member) => avatar(initials(member.display_name, member.email))) : avatar('?')}</span>
            <span class="person-text">
              <strong>${members.length ? members.map(nameOf).join(' and ') : 'Empty space'}</strong>
              <small>${members.map((member) => member.email).join(', ')}</small>
            </span>
          </a>
        </td>
        <td data-label="State">${stateBadges(row)}</td>
        <td data-label="Started on">${row.started_on ? started(row.started_on) : html`<span class="muted">Not set</span>`}</td>
        <td data-label="Created">${fmtDate(row.created_at)}</td>
        <td data-label="Items" class="num">${fmtNum(row.items)}</td>
        <td data-label="Last activity">${row.last_activity ? html`<span title="${fmtDateTime(row.last_activity)}">${ago(row.last_activity)}</span>` : html`<span class="muted">Nothing yet</span>`}</td>
      </tr>`;
  };

  const table = createTable({
    columns: COLUMNS,
    label: 'Couples',
    row: rowHtml,
    empty: () => ({
      glyph: 'heart',
      title: 'No spaces match these filters',
      text: 'Try a different search, widen the dates or clear the filters.',
      action: html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>`,
    }),
    onPage: (page) => patch({ page: page > 1 ? page : '' }),
    onSize: (size) => patch({ size: size === SIZES[0] ? '' : size, page: '' }),
  });
  host.querySelector('[data-slot="table"]').replaceWith(table.node);

  async function load({ quiet = false } = {}) {
    const { page, size } = paging(params);
    const filter = query(params);
    pending = table.run(() => api.couples({ ...filter, limit: size, skip: (page - 1) * size }), { quiet, page, size });
    const result = await pending;
    if (!alive) return;
    if (!result) {
      filters.setCount('');
      return;
    }
    filters.setCount(active ? plural(result.total, 'space matches', 'spaces match') : plural(result.total, 'space', 'spaces'));
  }

  function closeDrawer() {
    if (!drawer) return;
    const layer = drawer;
    drawer = null;
    drawerId = '';
    current = null;
    layer.close();
  }

  const head = (title, sub) => html`
    <header class="drawer-head">
      <div class="person big">
        ${title}
        ${sub}
      </div>
      <button type="button" class="btn btn-ghost btn-icon btn-sm" data-close aria-label="Close space details">${icon('x', 16)}</button>
    </header>`;

  function renderDetail(row, detail) {
    const counts = detail.counts || {};
    const peak = Math.max(1, ...KINDS.map(([kind]) => Number(counts[kind] || 0)));
    const members = detail.members || [];
    drawer.setLabel('Shared space details');
    paint(drawer.panel, html`
      ${head(
        html`<span class="avatar-pair lg">${members.length ? members.slice(0, 2).map((member) => avatar(initials(member.display_name, member.email), 'lg')) : avatar('?', 'lg')}</span>`,
        html`<span class="person-text"><strong>${members.length ? members.map(nameOf).join(' and ') : 'Empty space'}</strong><small>Shared space</small></span>`,
      )}
      <div class="drawer-body">
        <div class="drawer-badges">${stateBadges(row)}</div>

        <section class="dsec">
          <h3>Members <span class="count-pill">${fmtNum(members.length)}</span></h3>
          <ul class="rows tight">
            ${members.map((member) => html`
              <li>
                <a class="row-link" href="${link('/users', { open: member.user_id })}">
                  ${avatar(initials(member.display_name, member.email))}
                  <span class="row-main">
                    <strong>${member.display_name || 'No name yet'}</strong>
                    <small>${member.email}</small>
                  </span>
                  <span class="row-side">
                    ${member.status === 'suspended' ? badge('Suspended', 'bad') : ''}
                    <small>${plural(member.items, 'item', 'items')} · ${ago(member.last_seen)}</small>
                  </span>
                  ${icon('chevron-right', 16)}
                </a>
              </li>`)}
          </ul>
          ${isPaired(row) ? '' : html`<p class="note-box">${icon('clock', 16)}<span>Waiting for a partner to join with the code.</span></p>`}
        </section>

        <section class="dsec">
          <h3>Details</h3>
          <dl class="facts">
            <div><dt>Together since</dt><dd>${started(row.started_on)}</dd></div>
            <div><dt>Space created</dt><dd>${fmtDate(row.created_at)}</dd></div>
            <div><dt>Last activity</dt><dd>${row.last_activity ? html`<span title="${fmtDateTime(row.last_activity)}">${ago(row.last_activity)}</span>` : 'Nothing yet'}</dd></div>
            <div><dt>Space ID</dt><dd><span class="copy-row"><code class="truncate">${row.id}</code><button type="button" class="icon-btn" data-copy="${row.id}" aria-label="Copy space ID">${icon('copy', 14)}</button></span></dd></div>
          </dl>
        </section>

        <section class="dsec">
          <h3>What they have added <span class="count-pill">${fmtNum(row.items)}</span></h3>
          <p class="privacy-line">${icon('shield', 15)}<span>${PRIVACY_LINE}</span></p>
          <ul class="meters">
            ${KINDS.map(([kind, name]) => {
              const count = Number(counts[kind] || 0);
              return html`
                <li class="${count ? '' : 'is-zero'}">
                  <span class="meter-name">${name}</span>
                  <span class="meter-bar" aria-hidden="true"><i style="width:${Math.round((count / peak) * 100)}%"></i></span>
                  <span class="meter-num">${fmtNum(count)}</span>
                </li>`;
            })}
          </ul>
        </section>

        <section class="dsec danger-zone">
          <h3>Delete this space</h3>
          <p class="muted small">Removes the shared space and everything in it for both people. Their accounts stay.</p>
          <button type="button" class="btn btn-danger btn-sm" data-act="delete">${icon('trash', 15)}Delete space</button>
        </section>
      </div>`);
  }

  async function findRow(id) {
    if (pending) await pending;
    const local = table.rows.find((row) => row.id === id);
    if (local) return local;
    for (let skip = 0; skip < 10000; skip += 500) {
      const result = await api.couples({ limit: 500, skip });
      const hit = result.rows.find((row) => row.id === id);
      if (hit) return hit;
      if (result.rows.length < 500) break;
    }
    return null;
  }

  async function loadDetail(id) {
    detailTicket += 1;
    const mine = detailTicket;
    paint(drawer.panel, html`
      ${head(html`<span class="skeleton" style="width:52px;height:52px;border-radius:50%"></span>`, html`<span class="person-text"><span class="skeleton" style="width:200px;height:16px"></span><span class="skeleton" style="width:120px;height:12px;margin-top:8px"></span></span>`)}
      <div class="drawer-body" aria-busy="true">
        ${Array.from({ length: 4 }, () => html`<span class="skeleton block" style="height:84px;margin-bottom:16px"></span>`)}
      </div>`);
    try {
      const row = await findRow(id);
      if (mine !== detailTicket || !drawer) return;
      if (!row) throw new Error('This space no longer exists.');
      const detail = await api.coupleDetail(row);
      if (mine !== detailTicket || !drawer) return;
      current = row;
      renderDetail(row, detail);
    } catch (error) {
      if (mine !== detailTicket || !drawer) return;
      current = null;
      paint(drawer.panel, html`
        ${head(html`<strong>Space details</strong>`, '')}
        <div class="drawer-body">${errorState(error.message || 'Something went wrong')}</div>`);
    }
  }

  async function remove() {
    if (!current) return;
    const row = current;
    const names = (row.members || []).map(nameOf).join(' and ') || 'this space';
    const done = await confirmDialog({
      title: 'Delete this shared space?',
      body: `Everything ${names} saved together is removed for good. Their accounts stay and they can start a new space. This cannot be undone.`,
      confirmLabel: 'Delete space',
      tone: 'danger',
      phrase: 'DELETE',
      phraseLabel: 'Type DELETE to confirm',
      action: () => api.deleteCouple(row.id),
    });
    if (!done) return;
    toast('The shared space was deleted');
    patch({ open: '' }, { replace: true });
    load({ quiet: true });
    ctx.refresh();
  }

  function syncDrawer() {
    const id = params.get('open') || '';
    if (id === drawerId) return;
    if (!id) {
      closeDrawer();
      return;
    }
    drawerId = id;
    if (!drawer) {
      drawer = openLayer({ kind: 'drawer', label: 'Shared space details', onDismiss: () => patch({ open: '' }) });
      const layer = drawer;
      on(layer.panel, 'click', '[data-close]', () => layer.dismiss());
      on(layer.panel, 'click', '[data-act="delete"]', () => remove());
      on(layer.panel, 'click', '[data-retry]', () => loadDetail(drawerId));
      on(layer.panel, 'click', '[data-copy]', async (event, hit) => {
        const done = await copyText(hit.dataset.copy);
        toast(done ? 'Copied' : 'Copy is not available here', done ? 'ok' : 'info');
      });
    }
    loadDetail(id);
  }

  async function exportCsv(button) {
    await withBusy(button, async () => {
      try {
        const filter = query(params);
        const all = [];
        let wanted = 1;
        while (all.length < wanted && all.length < 20000) {
          const result = await api.couples({ ...filter, limit: 500, skip: all.length });
          if (!result.rows.length) break;
          all.push(...result.rows);
          wanted = result.total;
        }
        if (!all.length) {
          toast('Nothing to export for these filters', 'info');
          return;
        }
        download(`dearly-couples-${dayKey(now())}.csv`, toCsv(CSV, all));
        toast(`${plural(all.length, 'space', 'spaces')} exported`);
      } catch (error) {
        toast(error.message || 'The export did not finish', 'bad');
      }
    });
  }

  on(host, 'click', '[data-export]', (event, hit) => exportCsv(hit));
  on(host, 'click', '[data-clear-all]', () => patch(Object.fromEntries(LIST_KEYS.filter((key) => key !== 'sort' && key !== 'size').map((key) => [key, '']))));
  on(table.body, 'click', 'tr[data-id]', (event, row) => {
    if (event.target.closest('a, button, input, label')) return;
    patch({ open: row.dataset.id });
  });

  function update(next) {
    const before = listKey(params);
    params = next;
    active = filters.sync(params);
    if (listKey(params) !== before) load();
    syncDrawer();
  }

  active = filters.sync(params);
  load();
  syncDrawer();

  return {
    update,
    destroy() {
      alive = false;
      closeDrawer();
    },
  };
}
