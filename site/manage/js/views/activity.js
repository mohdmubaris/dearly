import { api } from '../data.js';
import { html, paint, on, plural, fmtDateTime, ago, clip, toCsv, download, dayKey, now } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, link } from '../router.js';
import { pageHead, createFilters, createTable, toast, withBusy, badge } from '../ui.js';
import { ACTIONS, ACTION_LABEL, ACTION_TONE, CONTENT_TYPE_LABEL, AUDIENCE_LABEL, LEVELS, FEATURES } from '../labels.js';

const LEVEL_LABEL = Object.fromEntries(LEVELS);
const FEATURE_LABEL = Object.fromEntries(FEATURES.map(([key, label]) => [key, label]));
const CONFIG_LABEL = {
  maintenance: 'Maintenance mode',
  min_version: 'Minimum app version',
  support: 'Support details',
  features: 'Feature switches',
};

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search by target, action or admin' },
  { key: 'action', label: 'Action', options: [['', 'All'], ...ACTIONS] },
  { key: 'admin', label: 'Admin', options: [['', 'All']] },
  { key: 'from', type: 'date', label: 'From' },
  { key: 'to', type: 'date', label: 'To' },
];

const COLUMNS = [
  { label: 'When' },
  { label: 'Admin' },
  { label: 'Action' },
  { label: 'Target' },
  { label: 'Details' },
];

const SIZES = [25, 50, 100];
const LIST_KEYS = ['q', 'action', 'admin', 'from', 'to', 'page', 'size'];

const query = (params) => ({
  q: params.get('q') || '',
  action: params.get('action') || '',
  admin: params.get('admin') || '',
  from: params.get('from') || '',
  to: params.get('to') || '',
});

const paging = (params) => ({
  page: Math.max(1, Number(params.get('page')) || 1),
  size: SIZES.includes(Number(params.get('size'))) ? Number(params.get('size')) : SIZES[0],
});

const cap = (text) => {
  const value = String(text ?? '');
  return value ? value[0].toUpperCase() + value.slice(1) : '';
};

function describe(entry) {
  const detail = entry.detail && typeof entry.detail === 'object' ? entry.detail : {};
  const action = entry.action || '';
  if (action === 'user.status' || action === 'user.role') {
    return detail.from || detail.to ? `${cap(detail.from || 'unknown')} to ${String(detail.to || 'unknown')}` : '';
  }
  if (action === 'devices.revoke') return detail.count === undefined ? '' : plural(detail.count, 'device', 'devices');
  if (action === 'content.bulk') return detail.count === undefined ? '' : plural(detail.count, 'entry', 'entries');
  if (action.startsWith('content.')) {
    const parts = [];
    if (detail.text) parts.push(`"${clip(detail.text, 80)}"`);
    if (detail.active === false) parts.push('switched off');
    return parts.join(', ');
  }
  if (action.startsWith('help.')) return detail.title || '';
  if (action.startsWith('announcement.')) {
    const parts = [];
    if (detail.level) parts.push(LEVEL_LABEL[detail.level] || detail.level);
    if (detail.audience) parts.push(AUDIENCE_LABEL[detail.audience] || detail.audience);
    if (detail.active === false) parts.push('Switched off');
    return parts.join(', ');
  }
  if (action === 'config.update') {
    if (entry.target === 'maintenance') return detail.on ? 'Switched on' : 'Switched off';
    if (entry.target === 'min_version') return detail.value ? `Now ${detail.value}` : '';
    if (entry.target === 'support') return [detail.email, detail.hours].filter(Boolean).join(', ');
    if (entry.target === 'features') {
      return Object.entries(detail).map(([key, value]) => `${FEATURE_LABEL[key] || key} ${value === false ? 'off' : 'on'}`).join(', ');
    }
  }
  return Object.entries(detail)
    .filter(([, value]) => value === null || typeof value !== 'object')
    .map(([key, value]) => `${key}: ${value}`)
    .join(', ');
}

function target(entry) {
  const action = entry.action || '';
  const value = entry.target || '';
  if (!value) return html`<span class="muted">None</span>`;
  if (action === 'user.status' || action === 'user.role' || action === 'devices.revoke') {
    return html`<a class="text-link" href="${link('/users', { q: value })}">${value}</a>`;
  }
  if (action === 'user.delete') return html`<span>${value}</span>`;
  if (action === 'couple.delete') return html`<code class="truncate" title="${value}">${clip(value, 14)}</code>`;
  if (action.startsWith('content.')) return html`<span>${CONTENT_TYPE_LABEL[value] || value}</span>`;
  if (action === 'help.create' || action === 'help.update') {
    return html`<a class="text-link" href="${link('/help', { edit: value })}">${value}</a>`;
  }
  if (action === 'config.update') return html`<a class="text-link" href="${link('/settings')}">${CONFIG_LABEL[value] || value}</a>`;
  return html`<span>${clip(value, 60)}</span>`;
}

const CSV = [
  { label: 'When', value: (row) => row.created_at },
  { label: 'Admin', value: (row) => row.admin_email || '' },
  { label: 'Action', value: (row) => ACTION_LABEL[row.action] || row.action },
  { label: 'Target', value: (row) => row.target || '' },
  { label: 'Details', value: (row) => describe(row) },
];

export function mount(host) {
  let params = route().params;
  let alive = true;
  let active = 0;

  paint(host, html`
    ${pageHead({
      title: 'Activity log',
      sub: 'What admins changed, and when.',
      actions: html`<button type="button" class="btn btn-ghost btn-sm" data-export>${icon('download', 15)}Export CSV</button>`,
    })}
    <div data-slot="filters"></div>
    <div data-slot="table"></div>`);

  const filters = createFilters({
    fields: FIELDS,
    label: 'Filter the activity log',
    onChange: (changes, { typing }) => patch({ ...changes, page: '' }, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const rowHtml = (entry) => {
    const mine = api.me && entry.admin_id === api.me.id;
    const detail = describe(entry);
    return html`
      <tr>
        <td class="cell-main">
          <span class="when">
            <strong>${ago(entry.created_at)}</strong>
            <small>${fmtDateTime(entry.created_at)}</small>
          </span>
        </td>
        <td data-label="Admin">
          <span class="who">${entry.admin_email || html`<span class="muted">Removed admin</span>`}${mine ? badge('You', 'mute') : ''}</span>
        </td>
        <td data-label="Action">${badge(ACTION_LABEL[entry.action] || entry.action, ACTION_TONE[entry.action] || 'mute')}</td>
        <td data-label="Target">${target(entry)}</td>
        <td data-label="Details" class="cell-detail">${detail || html`<span class="muted">No details</span>`}</td>
      </tr>`;
  };

  const table = createTable({
    columns: COLUMNS,
    label: 'Activity log',
    row: rowHtml,
    empty: () => (active
      ? {
        glyph: 'activity',
        title: 'Nothing matches these filters',
        text: 'Try a different search, widen the dates or clear the filters.',
        action: html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>`,
      }
      : {
        glyph: 'activity',
        title: 'Nothing logged yet',
        text: 'Changes admins make to accounts, content and settings are listed here.',
      }),
    onPage: (page) => patch({ page: page > 1 ? page : '' }),
    onSize: (size) => patch({ size: size === SIZES[0] ? '' : size, page: '' }),
  });
  host.querySelector('[data-slot="table"]').replaceWith(table.node);

  async function load() {
    const { page, size } = paging(params);
    const result = await table.run(() => api.audit({ ...query(params), limit: size, skip: (page - 1) * size }), { page, size });
    if (!alive) return;
    if (!result) {
      filters.setCount('');
      return;
    }
    filters.setCount(active ? plural(result.total, 'entry matches', 'entries match') : plural(result.total, 'entry', 'entries'));
  }

  async function loadAdmins() {
    try {
      const rows = await api.admins();
      if (!alive) return;
      filters.setOptions('admin', [['', 'All'], ...rows.map((row) => [row.email, row.display_name ? `${row.display_name} (${row.email})` : row.email])]);
      active = filters.sync(params);
    } catch (error) {
      return;
    }
  }

  async function exportCsv(button) {
    await withBusy(button, async () => {
      try {
        const all = [];
        let wanted = 1;
        while (all.length < wanted && all.length < 20000) {
          const result = await api.audit({ ...query(params), limit: 500, skip: all.length });
          if (!result.rows.length) break;
          all.push(...result.rows);
          wanted = result.total;
        }
        if (!all.length) {
          toast('Nothing to export for these filters', 'info');
          return;
        }
        download(`dearly-activity-${dayKey(now())}.csv`, toCsv(CSV, all));
        toast(`${plural(all.length, 'entry', 'entries')} exported`);
      } catch (error) {
        toast(error.message || 'The export did not finish', 'bad');
      }
    });
  }

  on(host, 'click', '[data-export]', (event, hit) => exportCsv(hit));
  on(host, 'click', '[data-clear-all]', () => patch(Object.fromEntries(LIST_KEYS.filter((key) => key !== 'size').map((key) => [key, '']))));

  function update(next) {
    const before = LIST_KEYS.map((key) => params.get(key) || '').join('|');
    params = next;
    active = filters.sync(params);
    if (LIST_KEYS.map((key) => params.get(key) || '').join('|') !== before) load();
  }

  active = filters.sync(params);
  load();
  loadAdmins();

  return {
    update,
    destroy() {
      alive = false;
    },
  };
}
