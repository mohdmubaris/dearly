import { api } from '../data.js';
import { html, paint, on, fmtNum, fmtCompact, fmtDay, fmtLong, plural, percent, now, DAY, ago, dayKey, fmtDateTime } from '../util.js';
import { icon } from '../icons.js';
import { link } from '../router.js';
import { pageHead, errorState, badge } from '../ui.js';
import { areaChart, columnChart, rankedBars, segmentedBar } from '../charts.js';
import { KINDS, PLATFORMS, TICKET_STATUS_LABEL, TICKET_STATUS_TONE, PRIORITY_LABEL, PRIORITY_TONE, PRIVACY_LINE } from '../labels.js';

const weekday = new Intl.DateTimeFormat('en-GB', { weekday: 'short', day: 'numeric', month: 'short' });
const total = (list) => list.reduce((sum, value) => sum + Number(value || 0), 0);

const skeleton = () => html`
  <div class="tiles" aria-hidden="true">
    ${Array.from({ length: 8 }, () => html`<div class="tile glass"><span class="skeleton" style="width:36px;height:36px"></span><span class="skeleton" style="width:60%;height:12px"></span><span class="skeleton" style="width:44%;height:28px"></span><span class="skeleton" style="width:72%;height:12px"></span></div>`)}
  </div>
  <div class="grid" aria-hidden="true">
    <div class="card glass-strong span-8"><span class="skeleton" style="width:30%;height:16px"></span><span class="skeleton block" style="height:240px;margin-top:20px"></span></div>
    <div class="card glass-strong span-4"><span class="skeleton" style="width:50%;height:16px"></span><span class="skeleton block" style="height:240px;margin-top:20px"></span></div>
  </div>`;

function tile({ label, value, sub, glyph, href, delta = null }) {
  const body = html`
    <span class="tile-top"><span class="tile-icon">${icon(glyph, 18)}</span>${href ? html`<span class="tile-go">${icon('arrow-up-right', 16)}</span>` : ''}</span>
    <span class="tile-label">${label}</span>
    <strong class="tile-value">${value}</strong>
    ${delta === null
      ? html`<span class="tile-sub">${sub}</span>`
      : html`<span class="tile-sub tile-delta ${delta > 0 ? 'up' : delta < 0 ? 'down' : ''}">${delta === 0 ? '' : icon(delta > 0 ? 'arrow-up' : 'arrow-down', 13)}${sub}</span>`}`;
  return href ? html`<a class="tile glass" href="${href}">${body}</a>` : html`<div class="tile glass">${body}</div>`;
}

const chartCard = ({ key, span, title, sub, figure = null, table, extra = '' }) => html`
  <section class="card glass-strong chart-card ${span}" data-card="${key}">
    <header class="card-head">
      <div class="card-head-text">
        <h2 class="card-title">${title}</h2>
        <p class="card-sub">${sub}</p>
      </div>
      ${figure ? html`<p class="card-figure"><strong>${figure.value}</strong><span>${figure.label}</span></p>` : ''}
      <button type="button" class="btn btn-ghost btn-icon btn-sm" data-toggle-table aria-pressed="false" aria-label="Show ${title} as a table" title="Show as a table">${icon('table', 16)}</button>
    </header>
    <div class="chart-view">
      <div data-plot></div>
      ${extra}
    </div>
    <div class="chart-table" tabindex="0" role="region" aria-label="${title} as a table" hidden>${table}</div>
  </section>`;

const dataTable = (heads, rows) => html`
  <table class="mini">
    <thead><tr>${heads.map((head, index) => html`<th scope="col" class="${index ? 'num' : ''}">${head}</th>`)}</tr></thead>
    <tbody>${rows.map((row) => html`<tr>${row.map((cell, index) => (index ? html`<td class="num">${cell}</td>` : html`<th scope="row">${cell}</th>`))}</tr>`)}</tbody>
  </table>`;

export function mount(host) {
  let charts = [];
  let alive = true;
  let loaded = false;

  paint(host, html`
    ${pageHead({
      title: 'Overview',
      sub: fmtLong(now()),
      actions: html`<button type="button" class="btn btn-ghost btn-sm" data-refresh>${icon('refresh', 15)}Refresh</button>`,
    })}
    <div data-body></div>`);
  const body = host.querySelector('[data-body]');

  function clearCharts() {
    charts.forEach((chart) => chart.destroy());
    charts = [];
  }

  function render(stats, latest) {
    clearCharts();
    const signups = stats.signups_daily || [];
    const items = stats.items_daily || [];
    const dayAt = (index, length) => now() - (length - 1 - index) * DAY;
    const waiting = stats.couples_total - stats.couples_paired;
    const week = total(signups.slice(-7));
    const before = total(signups.slice(-14, -7));
    const delta = week - before;
    const kinds = KINDS.map(([key, label]) => ({ key, label, value: Number((stats.items_by_kind || {})[key] || 0) }));
    const known = new Set(KINDS.map(([key]) => key));
    const other = Object.entries(stats.items_by_kind || {}).filter(([key]) => !known.has(key)).reduce((sum, [, count]) => sum + Number(count), 0);
    if (other) kinds.push({ key: 'other', label: 'Other', value: other });
    kinds.sort((a, b) => b.value - a.value);
    const platforms = PLATFORMS.map(([key, label], index) => ({ key, label, slot: index + 1, value: Number((stats.devices_by_platform || {})[key] || 0) }));
    const devices = total(platforms.map((part) => part.value));
    const needReply = latest.counts.open;

    const tiles = [
      { label: 'Users', value: fmtCompact(stats.users_total), sub: `${fmtNum(stats.users_suspended)} suspended`, glyph: 'users', href: link('/users') },
      { label: 'Active in 7 days', value: fmtCompact(stats.users_active_7d), sub: `${percent(stats.users_active_7d, stats.users_total)}% of all users`, glyph: 'activity', href: link('/users', { seen: '7d' }) },
      {
        label: 'New in 7 days',
        value: fmtCompact(stats.users_new_7d),
        sub: delta === 0 ? 'Same as the 7 days before' : `${fmtNum(Math.abs(delta))} ${delta > 0 ? 'more' : 'fewer'} than the 7 days before`,
        delta,
        glyph: 'user-plus',
        href: link('/users', { from: dayKey(now() - 6 * DAY), sort: 'newest' }),
      },
      { label: 'Couples', value: fmtCompact(stats.couples_total), sub: `${fmtNum(waiting)} waiting for a partner`, glyph: 'heart', href: link('/couples') },
      { label: 'Paired', value: `${percent(stats.couples_paired, stats.couples_total)}%`, sub: `${fmtNum(stats.couples_paired)} of ${fmtNum(stats.couples_total)} spaces`, glyph: 'link', href: link('/couples', { state: 'paired' }) },
      { label: 'Open tickets', value: fmtCompact(stats.tickets_open), sub: `${fmtNum(needReply)} need a reply`, glyph: 'support', href: link('/support', { status: 'open' }) },
      { label: 'Items', value: fmtCompact(stats.items_total), sub: `${fmtNum(stats.items_new_7d)} added in 7 days`, glyph: 'box', href: '' },
      { label: 'Devices', value: fmtCompact(stats.devices_total), sub: 'signed in across all platforms', glyph: 'phone', href: '' },
    ];

    const quick = [
      { label: 'Suspended accounts', count: stats.users_suspended, glyph: 'ban', href: link('/users', { status: 'suspended' }) },
      { label: 'Waiting for a partner', count: waiting, glyph: 'clock', href: link('/couples', { state: 'waiting' }) },
      { label: 'Inactive for 30 days or more', glyph: 'moon', href: link('/users', { seen: 'inactive' }) },
      { label: 'Urgent requests', glyph: 'flag', href: link('/support', { priority: 'urgent' }) },
      { label: 'Write an announcement', glyph: 'megaphone', href: link('/announcements', { edit: 'new' }) },
      { label: 'Maintenance mode', glyph: 'tool', href: link('/settings') },
    ];

    paint(body, html`
      <div class="tiles">${tiles.map(tile)}</div>
      <p class="privacy-line">${icon('shield', 15)}<span>${PRIVACY_LINE}</span></p>
      <div class="grid">
        ${chartCard({
          key: 'signups',
          span: 'span-8',
          title: 'Sign-ups',
          sub: `Last ${signups.length} days`,
          figure: { value: fmtNum(total(signups)), label: 'new accounts' },
          table: dataTable(['Day', 'Sign-ups'], signups.map((value, index) => [weekday.format(dayAt(index, signups.length)), fmtNum(value)]).reverse()),
        })}
        ${chartCard({
          key: 'platforms',
          span: 'span-4',
          title: 'Devices by platform',
          sub: 'Signed-in devices',
          figure: { value: fmtNum(devices), label: 'devices' },
          table: dataTable(['Platform', 'Devices', 'Share'], platforms.map((part) => [part.label, fmtNum(part.value), `${percent(part.value, devices)}%`])),
          extra: html`
            <ul class="legend-list">
              ${platforms.map((part) => html`
                <li data-key="${part.key}">
                  <i class="swatch slot-${part.slot}" aria-hidden="true"></i>
                  <span class="legend-name">${part.label}</span>
                  <span class="legend-num">${fmtNum(part.value)}</span>
                  <span class="legend-share">${percent(part.value, devices)}%</span>
                </li>`)}
            </ul>`,
        })}
        ${chartCard({
          key: 'items',
          span: 'span-7',
          title: 'Items created',
          sub: `Last ${items.length} days, all kinds together`,
          figure: { value: fmtNum(total(items)), label: 'items' },
          table: dataTable(['Day', 'Items'], items.map((value, index) => [weekday.format(dayAt(index, items.length)), fmtNum(value)]).reverse()),
        })}
        ${chartCard({
          key: 'kinds',
          span: 'span-5',
          title: 'Items by kind',
          sub: 'Everything couples have saved, by type',
          table: dataTable(['Kind', 'Items', 'Share'], kinds.map((row) => [row.label, fmtNum(row.value), `${percent(row.value, stats.items_total)}%`])),
        })}
        <section class="card glass-strong span-8">
          <header class="card-head">
            <div class="card-head-text">
              <h2 class="card-title">Latest tickets</h2>
              <p class="card-sub">Most recent activity first</p>
            </div>
            <a class="btn btn-soft btn-sm" href="${link('/support')}">Open inbox</a>
          </header>
          ${latest.rows.length ? html`
            <ul class="rows">
              ${latest.rows.map((ticket) => html`
                <li>
                  <a class="row-link" href="${link('/support', { ticket: ticket.id })}">
                    <span class="row-main">
                      <strong>${ticket.subject || 'No subject'}</strong>
                      <small>${ticket.email} · ${ticket.category}</small>
                    </span>
                    <span class="row-side">
                      ${ticket.priority === 'high' || ticket.priority === 'urgent' ? badge(PRIORITY_LABEL[ticket.priority], PRIORITY_TONE[ticket.priority]) : ''}
                      ${badge(TICKET_STATUS_LABEL[ticket.status] || ticket.status, TICKET_STATUS_TONE[ticket.status])}
                      <small title="${fmtDateTime(ticket.updated_at)}">${ago(ticket.updated_at)}</small>
                    </span>
                  </a>
                </li>`)}
            </ul>` : html`<p class="card-empty">No support requests yet.</p>`}
        </section>
        <section class="card glass-strong span-4">
          <header class="card-head">
            <div class="card-head-text">
              <h2 class="card-title">Quick links</h2>
              <p class="card-sub">Filtered views you open often</p>
            </div>
          </header>
          <ul class="rows">
            ${quick.map((entry) => html`
              <li>
                <a class="row-link quick" href="${entry.href}">
                  <span class="quick-icon">${icon(entry.glyph, 16)}</span>
                  <span class="row-main"><strong>${entry.label}</strong></span>
                  ${entry.count === undefined ? '' : html`<span class="count-pill">${fmtNum(entry.count)}</span>`}
                  ${icon('chevron-right', 16)}
                </a>
              </li>`)}
          </ul>
        </section>
      </div>`);

    const plot = (key) => body.querySelector(`[data-card="${key}"] [data-plot]`);
    const signupHost = plot('signups');
    signupHost.classList.add('tall');
    charts.push(areaChart(signupHost, {
      values: signups.map(Number),
      labels: signups.map((unused, index) => fmtDay(dayAt(index, signups.length))),
      details: signups.map((unused, index) => weekday.format(dayAt(index, signups.length))),
      noun: { one: 'sign-up', many: 'sign-ups' },
      label: `Sign-ups per day for the last ${signups.length} days, ${fmtNum(total(signups))} in total. Use the arrow keys to read each day.`,
    }));
    const itemHost = plot('items');
    itemHost.classList.add('tall');
    charts.push(columnChart(itemHost, {
      values: items.map(Number),
      labels: items.map((unused, index) => fmtDay(dayAt(index, items.length))),
      details: items.map((unused, index) => weekday.format(dayAt(index, items.length))),
      noun: { one: 'item', many: 'items' },
      label: `Items created per day for the last ${items.length} days, ${fmtNum(total(items))} in total. Use the arrow keys to read each day.`,
    }));
    charts.push(rankedBars(plot('kinds'), {
      rows: kinds,
      noun: { one: 'item', many: 'items' },
      label: 'Items by kind, largest first. Use the arrow keys to read each kind.',
    }));
    const legend = body.querySelector('.legend-list');
    const bar = segmentedBar(plot('platforms'), {
      parts: platforms,
      noun: { one: 'device', many: 'devices' },
      label: 'Signed-in devices split by platform. Use the arrow keys to read each platform.',
      onActive(key) {
        legend.querySelectorAll('li').forEach((item) => item.classList.toggle('on', item.dataset.key === key));
      },
    });
    charts.push(bar);
    legend.addEventListener('pointerover', (event) => {
      const item = event.target.closest('li');
      bar.highlight(item ? item.dataset.key : null);
    });
    legend.addEventListener('pointerleave', () => bar.highlight(null));
  }

  async function load() {
    if (loaded) body.classList.add('is-stale');
    else paint(body, skeleton());
    try {
      const [stats, latest] = await Promise.all([api.stats(), api.tickets({ limit: 6 })]);
      if (!alive) return;
      render(stats, latest);
      loaded = true;
    } catch (error) {
      if (!alive) return;
      clearCharts();
      loaded = false;
      paint(body, html`<section class="card glass-strong">${errorState(error.message || 'Something went wrong')}</section>`);
    } finally {
      body.classList.remove('is-stale');
    }
  }

  on(host, 'click', '[data-refresh], [data-retry]', () => load());
  on(host, 'click', '[data-toggle-table]', (event, button) => {
    const card = button.closest('.chart-card');
    const table = card.querySelector('.chart-table');
    const view = card.querySelector('.chart-view');
    const showTable = table.hidden;
    table.hidden = !showTable;
    view.hidden = showTable;
    button.setAttribute('aria-pressed', String(showTable));
    const title = card.querySelector('.card-title').textContent;
    button.setAttribute('aria-label', showTable ? `Show ${title} as a chart` : `Show ${title} as a table`);
    button.title = showTable ? 'Show as a chart' : 'Show as a table';
    paint(button, icon(showTable ? 'chart' : 'table', 16));
  });

  load();

  return {
    update() {},
    destroy() {
      alive = false;
      clearCharts();
    },
  };
}
