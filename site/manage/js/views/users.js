import { api } from '../data.js';
import { html, raw, paint, on, fmtNum, fmtDate, fmtDateTime, ago, plural, initials, toCsv, download, dayKey, now, copyText } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, link, linkWith } from '../router.js';
import { pageHead, createFilters, createTable, openLayer, confirmDialog, toast, withBusy, avatar, badge, dot, errorState } from '../ui.js';
import { KINDS, PLATFORMS, PLATFORM_LABEL, PLATFORM_ICON, TICKET_STATUS_LABEL, TICKET_STATUS_TONE, PRIVACY_LINE } from '../labels.js';

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search by name or email' },
  { key: 'status', label: 'Status', options: [['', 'All'], ['active', 'Active'], ['suspended', 'Suspended']] },
  { key: 'role', label: 'Role', options: [['', 'All'], ['user', 'User'], ['admin', 'Admin']] },
  { key: 'paired', label: 'Relationship', options: [['', 'All'], ['paired', 'Paired'], ['solo', 'Solo']] },
  { key: 'platform', label: 'Platform', options: [['', 'All'], ...PLATFORMS] },
  { key: 'seen', label: 'Last active', options: [['', 'Any time'], ['today', 'Today'], ['7d', 'Last 7 days'], ['30d', 'Last 30 days'], ['inactive', 'Inactive 30+ days']] },
  { key: 'from', type: 'date', label: 'Joined from' },
  { key: 'to', type: 'date', label: 'Joined to' },
  { key: 'sort', label: 'Sort', chip: false, options: [['', 'Recently active'], ['newest', 'Newest'], ['oldest', 'Oldest'], ['email', 'Email A to Z']] },
];

const COLUMNS = [
  { cls: 'cell-check', head: raw('<input type="checkbox" class="check" data-pick-all aria-label="Select everyone on this page">') },
  { label: 'User' },
  { label: 'Status' },
  { label: 'Role' },
  { label: 'Relationship' },
  { label: 'Platforms' },
  { label: 'Items', cls: 'num' },
  { label: 'Last active' },
  { label: 'Joined' },
];

const CSV = [
  { label: 'Name', value: (row) => row.display_name },
  { label: 'Email', value: (row) => row.email },
  { label: 'Status', value: (row) => row.status },
  { label: 'Role', value: (row) => row.role },
  { label: 'Relationship', value: (row) => (row.paired ? 'paired' : 'solo') },
  { label: 'Partner email', value: (row) => row.partner_email || '' },
  { label: 'Platforms', value: (row) => (row.platforms || []).join(' ') },
  { label: 'Devices', value: (row) => Number(row.devices) },
  { label: 'Items', value: (row) => Number(row.items) },
  { label: 'Support requests', value: (row) => Number(row.tickets) },
  { label: 'Last active', value: (row) => row.last_seen || '' },
  { label: 'Joined', value: (row) => row.created_at },
  { label: 'User ID', value: (row) => row.id },
];

const SIZES = [25, 50, 100];
const LIST_KEYS = ['q', 'status', 'role', 'paired', 'platform', 'seen', 'from', 'to', 'sort', 'page', 'size'];

const query = (params) => ({
  q: params.get('q') || '',
  status: params.get('status') || '',
  role: params.get('role') || '',
  paired: params.get('paired') || '',
  platform: params.get('platform') || '',
  seen: params.get('seen') || '',
  from: params.get('from') || '',
  to: params.get('to') || '',
  sort: params.get('sort') || 'recent',
});

const paging = (params) => ({
  page: Math.max(1, Number(params.get('page')) || 1),
  size: SIZES.includes(Number(params.get('size'))) ? Number(params.get('size')) : SIZES[0],
});

const listKey = (params) => LIST_KEYS.map((key) => params.get(key) || '').join('|');

export function mount(host, ctx) {
  let params = route().params;
  let alive = true;
  let drawer = null;
  let drawerId = '';
  let detail = null;
  let detailTicket = 0;
  let active = 0;
  const selected = new Set();

  paint(host, html`
    ${pageHead({
      title: 'Users',
      sub: 'Everyone with a Dearly account. Open a row for devices, partner and counts.',
      actions: html`<button type="button" class="btn btn-ghost btn-sm" data-export>${icon('download', 15)}Export CSV</button>`,
    })}
    <div data-slot="filters"></div>
    <div class="bulk glass-strong" role="region" aria-label="Actions for selected users" hidden>
      <strong data-bulk-count></strong>
      <span class="bulk-actions">
        <button type="button" class="btn btn-danger btn-sm" data-bulk="suspended">${icon('ban', 15)}Suspend</button>
        <button type="button" class="btn btn-soft btn-sm" data-bulk="active">${icon('user-check', 15)}Reactivate</button>
        <button type="button" class="btn btn-ghost btn-sm" data-bulk="clear">Clear</button>
      </span>
    </div>
    <div data-slot="table"></div>`);

  const filters = createFilters({
    fields: FIELDS,
    label: 'Filter users',
    onChange: (changes, { typing }) => patch({ ...changes, page: '' }, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const rowHtml = (user) => html`
    <tr data-id="${user.id}" class="${selected.has(user.id) ? 'is-selected' : ''}">
      <td class="cell-check"><input type="checkbox" class="check" data-pick="${user.id}" aria-label="Select ${user.email}" ${selected.has(user.id) ? raw('checked') : ''}></td>
      <td class="cell-main">
        <a class="person" href="${linkWith({ open: user.id })}">
          ${avatar(initials(user.display_name, user.email))}
          <span class="person-text"><strong>${user.display_name || 'No name yet'}</strong><small>${user.email}</small></span>
        </a>
      </td>
      <td data-label="Status">${user.status === 'suspended' ? badge('Suspended', 'bad') : dot('Active', 'ok')}</td>
      <td data-label="Role">${user.role === 'admin' ? badge('Admin') : html`<span class="muted">User</span>`}</td>
      <td data-label="Relationship">
        ${user.paired
          ? html`<span class="stack"><span>Paired</span><small title="${user.partner_email || ''}">${user.partner_email || ''}</small></span>`
          : html`<span class="muted">${user.couple_id ? 'Solo' : 'No space yet'}</span>`}
      </td>
      <td data-label="Platforms">
        ${(user.platforms || []).length
          ? html`<span class="plats">${user.platforms.map((name) => html`<span class="plat">${PLATFORM_LABEL[name] || name || 'Unknown'}</span>`)}</span>`
          : html`<span class="muted">None</span>`}
      </td>
      <td data-label="Items" class="num">${fmtNum(user.items)}</td>
      <td data-label="Last active"><span title="${fmtDateTime(user.last_seen)}">${ago(user.last_seen)}</span></td>
      <td data-label="Joined">${fmtDate(user.created_at)}</td>
    </tr>`;

  const table = createTable({
    columns: COLUMNS,
    label: 'Users',
    row: rowHtml,
    empty: () => ({
      glyph: 'users',
      title: 'No users match these filters',
      text: 'Try a different search, widen the dates or clear the filters.',
      action: html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>`,
    }),
    onPage: (page) => patch({ page: page > 1 ? page : '' }),
    onSize: (size) => patch({ size: size === SIZES[0] ? '' : size, page: '' }),
  });
  host.querySelector('[data-slot="table"]').replaceWith(table.node);

  const bulkBar = host.querySelector('.bulk');
  const bulkCount = host.querySelector('[data-bulk-count]');

  function syncBulk() {
    bulkBar.hidden = selected.size === 0;
    bulkCount.textContent = `${fmtNum(selected.size)} selected`;
    const all = table.node.querySelector('[data-pick-all]');
    const boxes = [...table.node.querySelectorAll('[data-pick]')];
    boxes.forEach((box) => {
      box.checked = selected.has(box.dataset.pick);
      box.closest('tr').classList.toggle('is-selected', box.checked);
    });
    if (all) {
      all.checked = boxes.length > 0 && boxes.every((box) => box.checked);
      all.indeterminate = !all.checked && boxes.some((box) => box.checked);
    }
  }

  async function load({ quiet = false } = {}) {
    const { page, size } = paging(params);
    const filter = query(params);
    const result = await table.run(() => api.users({ ...filter, limit: size, skip: (page - 1) * size }), { quiet, page, size });
    if (!alive || !result) {
      if (alive && !result) filters.setCount('');
      return;
    }
    const present = new Set(result.rows.map((row) => row.id));
    [...selected].forEach((id) => {
      if (!present.has(id)) selected.delete(id);
    });
    syncBulk();
    filters.setCount(active ? `${plural(result.total, 'user matches', 'users match')}` : plural(result.total, 'user', 'users'));
  }

  function closeDrawer() {
    if (!drawer) return;
    const layer = drawer;
    drawer = null;
    drawerId = '';
    detail = null;
    layer.close();
  }

  const facts = (rows) => html`<dl class="facts">${rows.map(([name, value]) => html`<div><dt>${name}</dt><dd>${value}</dd></div>`)}</dl>`;

  function renderDetail() {
    const { profile, devices, couple, counts, tickets } = detail;
    const self = profile.id === api.me.id;
    const partner = couple ? couple.members.find((entry) => entry.user_id !== profile.id) : null;
    const peak = Math.max(1, ...KINDS.map(([kind]) => Number(counts[kind] || 0)));
    const sum = Object.values(counts).reduce((all, count) => all + Number(count), 0);
    const liveDevices = devices.filter((device) => !device.revoked).length;
    drawer.setLabel(`User ${profile.email}`);
    paint(drawer.panel, html`
      <header class="drawer-head">
        <div class="person big">
          ${avatar(initials(profile.display_name, profile.email), 'lg')}
          <span class="person-text">
            <strong>${profile.display_name || 'No name yet'}</strong>
            <small>${profile.email}</small>
          </span>
        </div>
        <button type="button" class="btn btn-ghost btn-icon btn-sm" data-close aria-label="Close user details">${icon('x', 16)}</button>
      </header>
      <div class="drawer-body">
        <div class="drawer-badges">
          ${profile.status === 'suspended' ? badge('Suspended', 'bad') : badge('Active', 'ok')}
          ${profile.role === 'admin' ? badge('Admin') : badge('User', 'mute')}
          ${self ? badge('This is you', 'info') : ''}
        </div>
        <div class="drawer-actions">
          ${profile.status === 'suspended'
            ? html`<button type="button" class="btn btn-soft btn-sm" data-act="activate">${icon('user-check', 15)}Reactivate</button>`
            : html`<button type="button" class="btn btn-soft btn-sm" data-act="suspend" ${self ? raw('disabled') : ''}>${icon('ban', 15)}Suspend</button>`}
          ${profile.role === 'admin'
            ? html`<button type="button" class="btn btn-soft btn-sm" data-act="demote" ${self ? raw('disabled') : ''}>${icon('shield', 15)}Remove admin</button>`
            : html`<button type="button" class="btn btn-soft btn-sm" data-act="promote">${icon('shield', 15)}Make admin</button>`}
          <button type="button" class="btn btn-soft btn-sm" data-act="revoke" ${liveDevices ? '' : raw('disabled')}>${icon('log-out', 15)}Sign out all devices</button>
          <button type="button" class="btn btn-danger btn-sm" data-act="delete" ${self ? raw('disabled') : ''}>${icon('trash', 15)}Delete account</button>
        </div>
        ${self ? html`<p class="hint">Some actions are off because this is the account you are signed in with.</p>` : ''}

        <section class="dsec">
          <h3>Profile</h3>
          ${facts([
            ['Joined', fmtDate(profile.created_at)],
            ['Last active', html`<span title="${fmtDateTime(profile.last_seen)}">${ago(profile.last_seen)}</span>`],
            ['Email', html`<span class="copy-row"><span class="truncate">${profile.email}</span><button type="button" class="icon-btn" data-copy="${profile.email}" aria-label="Copy email">${icon('copy', 14)}</button></span>`],
            ['User ID', html`<span class="copy-row"><code class="truncate">${profile.id}</code><button type="button" class="icon-btn" data-copy="${profile.id}" aria-label="Copy user ID">${icon('copy', 14)}</button></span>`],
          ])}
        </section>

        <section class="dsec">
          <h3>Relationship</h3>
          ${couple ? html`
            ${partner ? html`
              <a class="row-link boxed" href="${linkWith({ open: partner.user_id })}">
                ${avatar(initials(partner.display_name, partner.email))}
                <span class="row-main"><strong>${partner.display_name || 'No name yet'}</strong><small>${partner.email}</small></span>
                <span class="badge ok">Partner</span>
                ${icon('chevron-right', 16)}
              </a>` : html`<p class="note-box">${icon('clock', 16)}<span>Waiting for a partner to join this space.</span></p>`}
            ${facts([
              ['Together since', couple.started_on ? fmtDate(`${couple.started_on}T12:00:00`) : 'Not set'],
              ['Space created', fmtDate(couple.created_at)],
            ])}
            <a class="text-link" href="${link('/couples', { q: profile.email, open: couple.id })}">Open this space${icon('arrow-up-right', 14)}</a>` : html`<p class="note-box">${icon('info', 16)}<span>This person has not created or joined a space yet.</span></p>`}
        </section>

        <section class="dsec">
          <h3>Devices <span class="count-pill">${fmtNum(devices.length)}</span></h3>
          ${devices.length ? html`
            <ul class="device-list">
              ${devices.map((device) => html`
                <li class="${device.revoked ? 'is-off' : ''}">
                  <span class="device-icon">${icon(PLATFORM_ICON[device.platform] || 'phone', 18)}</span>
                  <span class="row-main">
                    <strong>${device.name || 'Unnamed device'}</strong>
                    <small>${PLATFORM_LABEL[device.platform] || device.platform || 'Unknown'}${device.app_version ? ` · version ${device.app_version}` : ''}</small>
                  </span>
                  <span class="row-side">
                    ${device.revoked ? badge('Signed out', 'mute') : ''}
                    <small title="${fmtDateTime(device.last_seen)}">${ago(device.last_seen)}</small>
                  </span>
                </li>`)}
            </ul>` : html`<p class="muted small">No devices have signed in.</p>`}
        </section>

        <section class="dsec">
          <h3>What they have added <span class="count-pill">${fmtNum(sum)}</span></h3>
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

        <section class="dsec">
          <h3>Support requests <span class="count-pill">${fmtNum(tickets.length)}</span></h3>
          ${tickets.length ? html`
            <ul class="rows tight">
              ${tickets.map((ticket) => html`
                <li>
                  <a class="row-link" href="${link('/support', { ticket: ticket.id })}">
                    <span class="row-main"><strong>${ticket.subject || 'No subject'}</strong><small>Updated ${ago(ticket.updated_at)}</small></span>
                    ${badge(TICKET_STATUS_LABEL[ticket.status] || ticket.status, TICKET_STATUS_TONE[ticket.status])}
                    ${icon('chevron-right', 16)}
                  </a>
                </li>`)}
            </ul>` : html`<p class="muted small">No support requests from this person.</p>`}
        </section>
      </div>`);
  }

  async function loadDetail(id, { quiet = false } = {}) {
    detailTicket += 1;
    const mine = detailTicket;
    if (!quiet) {
      paint(drawer.panel, html`
        <header class="drawer-head">
          <div class="person big"><span class="skeleton" style="width:52px;height:52px;border-radius:50%"></span><span class="person-text"><span class="skeleton" style="width:160px;height:16px"></span><span class="skeleton" style="width:210px;height:12px;margin-top:8px"></span></span></div>
          <button type="button" class="btn btn-ghost btn-icon btn-sm" data-close aria-label="Close user details">${icon('x', 16)}</button>
        </header>
        <div class="drawer-body" aria-busy="true">
          ${Array.from({ length: 4 }, () => html`<span class="skeleton block" style="height:84px;margin-bottom:16px"></span>`)}
        </div>`);
    }
    try {
      const result = await api.userDetail(id);
      if (mine !== detailTicket || !drawer) return;
      detail = result;
      renderDetail();
    } catch (error) {
      if (mine !== detailTicket || !drawer) return;
      detail = null;
      paint(drawer.panel, html`
        <header class="drawer-head">
          <strong>User details</strong>
          <button type="button" class="btn btn-ghost btn-icon btn-sm" data-close aria-label="Close user details">${icon('x', 16)}</button>
        </header>
        <div class="drawer-body">${errorState(error.message || 'Something went wrong')}</div>`);
    }
  }

  async function act(kind) {
    if (!detail) return;
    const { profile } = detail;
    const who = profile.display_name || profile.email;
    const after = (message) => {
      toast(message);
      load({ quiet: true });
      ctx.refresh();
    };
    if (kind === 'suspend' || kind === 'activate') {
      const next = kind === 'suspend' ? 'suspended' : 'active';
      const done = await confirmDialog({
        title: kind === 'suspend' ? `Suspend ${who}?` : `Reactivate ${who}?`,
        body: kind === 'suspend'
          ? 'They keep their account but lose access to their shared space until you reactivate them.'
          : 'They get access to their shared space again straight away.',
        confirmLabel: kind === 'suspend' ? 'Suspend account' : 'Reactivate account',
        tone: kind === 'suspend' ? 'danger' : 'primary',
        action: () => api.setUserStatus(profile.id, next),
      });
      if (!done) return;
      after(kind === 'suspend' ? `${who} is suspended` : `${who} is active again`);
      if (drawer) loadDetail(profile.id, { quiet: true });
    } else if (kind === 'promote' || kind === 'demote') {
      const next = kind === 'promote' ? 'admin' : 'user';
      const done = await confirmDialog({
        title: kind === 'promote' ? `Make ${who} an admin?` : `Remove admin access from ${who}?`,
        body: kind === 'promote'
          ? 'Admins can manage every account, reply to support and change app settings.'
          : 'They keep their Dearly account and lose access to this dashboard.',
        confirmLabel: kind === 'promote' ? 'Make admin' : 'Remove admin',
        tone: kind === 'promote' ? 'primary' : 'danger',
        action: () => api.setUserRole(profile.id, next),
      });
      if (!done) return;
      after(kind === 'promote' ? `${who} is now an admin` : `${who} is no longer an admin`);
      if (drawer) loadDetail(profile.id, { quiet: true });
    } else if (kind === 'revoke') {
      let count = 0;
      const done = await confirmDialog({
        title: `Sign ${who} out everywhere?`,
        body: 'Every device is signed out the next time it connects. They can sign in again with their password.',
        confirmLabel: 'Sign out all devices',
        tone: 'danger',
        action: async () => {
          count = await api.revokeDevices(profile.id);
        },
      });
      if (!done) return;
      after(`${plural(count, 'device', 'devices')} signed out`);
      if (drawer) loadDetail(profile.id, { quiet: true });
    } else if (kind === 'delete') {
      const done = await confirmDialog({
        title: `Delete ${who}?`,
        body: 'This removes the account and sign-in for good. If their partner stays, the shared space stays with the partner. This cannot be undone.',
        confirmLabel: 'Delete account',
        tone: 'danger',
        phrase: profile.email,
        phraseLabel: `Type ${profile.email} to confirm`,
        action: () => api.deleteUser(profile.id),
      });
      if (!done) return;
      selected.delete(profile.id);
      after(`${who} was deleted`);
      patch({ open: '' }, { replace: true });
    }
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
      drawer = openLayer({ kind: 'drawer', label: 'User details', onDismiss: () => patch({ open: '' }) });
      const layer = drawer;
      on(layer.panel, 'click', '[data-close]', () => layer.dismiss());
      on(layer.panel, 'click', '[data-act]', (event, hit) => act(hit.dataset.act));
      on(layer.panel, 'click', '[data-retry]', () => loadDetail(drawerId));
      on(layer.panel, 'click', '[data-copy]', async (event, hit) => {
        const done = await copyText(hit.dataset.copy);
        toast(done ? 'Copied' : 'Copy is not available here', done ? 'ok' : 'info');
      });
    }
    loadDetail(id);
  }

  async function bulk(status) {
    const targets = table.rows.filter((row) => selected.has(row.id) && row.id !== api.me.id && row.status !== status);
    if (!targets.length) {
      toast(status === 'suspended' ? 'Those accounts are already suspended' : 'Those accounts are already active', 'info');
      return;
    }
    const done = await confirmDialog({
      title: status === 'suspended' ? `Suspend ${plural(targets.length, 'account', 'accounts')}?` : `Reactivate ${plural(targets.length, 'account', 'accounts')}?`,
      body: status === 'suspended'
        ? 'They keep their accounts but lose access to their shared spaces until you reactivate them. Your own account is never included.'
        : 'They get access to their shared spaces again straight away.',
      confirmLabel: status === 'suspended' ? 'Suspend' : 'Reactivate',
      tone: status === 'suspended' ? 'danger' : 'primary',
      action: async () => {
        for (const row of targets) await api.setUserStatus(row.id, status);
      },
    });
    if (!done) {
      load({ quiet: true });
      return;
    }
    selected.clear();
    toast(status === 'suspended' ? `${plural(targets.length, 'account', 'accounts')} suspended` : `${plural(targets.length, 'account', 'accounts')} reactivated`);
    load({ quiet: true });
    ctx.refresh();
  }

  async function exportCsv(button) {
    await withBusy(button, async () => {
      try {
        const filter = query(params);
        const all = [];
        let wanted = 1;
        while (all.length < wanted && all.length < 20000) {
          const result = await api.users({ ...filter, limit: 500, skip: all.length });
          if (!result.rows.length) break;
          all.push(...result.rows);
          wanted = result.total;
        }
        if (!all.length) {
          toast('Nothing to export for these filters', 'info');
          return;
        }
        download(`dearly-users-${dayKey(now())}.csv`, toCsv(CSV, all));
        toast(`${plural(all.length, 'user', 'users')} exported`);
      } catch (error) {
        toast(error.message || 'The export did not finish', 'bad');
      }
    });
  }

  on(host, 'click', '[data-export]', (event, hit) => exportCsv(hit));
  on(host, 'click', '[data-bulk]', (event, hit) => {
    if (hit.dataset.bulk === 'clear') {
      selected.clear();
      syncBulk();
    } else {
      bulk(hit.dataset.bulk);
    }
  });
  on(host, 'click', '[data-clear-all]', () => patch(Object.fromEntries(LIST_KEYS.filter((key) => key !== 'sort' && key !== 'size').map((key) => [key, '']))));
  on(table.node, 'change', '[data-pick]', (event, box) => {
    if (box.checked) selected.add(box.dataset.pick);
    else selected.delete(box.dataset.pick);
    syncBulk();
  });
  on(table.node, 'change', '[data-pick-all]', (event, box) => {
    table.rows.forEach((row) => {
      if (box.checked) selected.add(row.id);
      else selected.delete(row.id);
    });
    syncBulk();
  });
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
