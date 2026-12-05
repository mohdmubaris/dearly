import { html, raw, make, paint, on, debounce, fmtNum, fmtDate } from './util.js';
import { icon } from './icons.js';

const FOCUSABLE = 'a[href], button:not([disabled]), input:not([disabled]):not([type="hidden"]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';
const layers = [];
let toastHost = null;
let openMenu = null;
let serial = 0;

export const nextId = (prefix) => {
  serial += 1;
  return `${prefix}-${serial}`;
};

const reachable = (root) => [...root.querySelectorAll(FOCUSABLE)].filter((node) => node.getClientRects().length > 0);

function syncLayers() {
  const top = layers[layers.length - 1];
  const app = document.getElementById('app');
  if (app) app.inert = layers.length > 0;
  layers.forEach((layer) => {
    layer.root.inert = layer !== top;
  });
  const page = document.documentElement;
  if (layers.length && !page.classList.contains('has-layer')) {
    page.style.setProperty('--scroll-gap', `${Math.max(0, window.innerWidth - page.clientWidth)}px`);
  }
  page.classList.toggle('has-layer', layers.length > 0);
}

export function openLayer({ kind = 'dialog', label = '', size = '', onDismiss = null } = {}) {
  const previous = document.activeElement;
  const root = make(html`
    <div class="layer layer-${kind}" data-size="${size}">
      <div class="layer-backdrop"></div>
      <section class="layer-panel glass-strong" role="dialog" aria-modal="true" aria-label="${label}" tabindex="-1"></section>
    </div>`);
  const panel = root.querySelector('.layer-panel');
  const layer = {
    root,
    panel,
    closed: false,
    locked: false,
    dismiss() {
      if (layer.locked || layer.closed) return;
      if (onDismiss) onDismiss();
      else layer.close();
    },
    close() {
      if (layer.closed) return;
      layer.closed = true;
      const index = layers.indexOf(layer);
      if (index !== -1) layers.splice(index, 1);
      root.classList.remove('in');
      syncLayers();
      setTimeout(() => root.remove(), 260);
      if (previous && previous.isConnected && typeof previous.focus === 'function') previous.focus({ preventScroll: true });
    },
    focusFirst() {
      const target = panel.querySelector('[data-autofocus]') || panel;
      target.focus({ preventScroll: true });
    },
    setLabel(text) {
      panel.setAttribute('aria-label', text);
    },
  };
  root.querySelector('.layer-backdrop').addEventListener('click', () => layer.dismiss());
  root.addEventListener('keydown', (event) => {
    if (event.key !== 'Tab') return;
    const items = reachable(panel);
    if (!items.length) {
      event.preventDefault();
      panel.focus();
      return;
    }
    const first = items[0];
    const last = items[items.length - 1];
    const active = document.activeElement;
    if (event.shiftKey && (active === first || active === panel)) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && active === last) {
      event.preventDefault();
      first.focus();
    }
  });
  document.body.append(root);
  layers.push(layer);
  syncLayers();
  root.getBoundingClientRect();
  root.classList.add('in');
  panel.focus({ preventScroll: true });
  return layer;
}

export const hasLayer = () => layers.length > 0;

export function closeMenu() {
  if (!openMenu) return false;
  const { node, anchor, release } = openMenu;
  openMenu = null;
  release();
  node.remove();
  anchor.setAttribute('aria-expanded', 'false');
  return true;
}

export function showMenu(anchor, items, { width = 260 } = {}) {
  if (openMenu && openMenu.anchor === anchor) {
    closeMenu();
    return;
  }
  closeMenu();
  const node = make(html`
    <div class="menu glass-strong" role="menu" style="width:${Number(width)}px">
      ${items.map((item, index) => html`
        <button type="button" class="menu-item" role="menuitem" data-index="${index}">
          ${item.icon ? icon(item.icon, 16) : ''}
          <span class="menu-text"><strong>${item.label}</strong>${item.hint ? html`<small>${item.hint}</small>` : ''}</span>
        </button>`)}
    </div>`);
  const host = anchor.closest('.layer') || document.body;
  host.append(node);
  const rect = anchor.getBoundingClientRect();
  const height = node.offsetHeight;
  const below = rect.bottom + 8 + height <= window.innerHeight - 8;
  const top = below ? rect.bottom + 8 : Math.max(8, rect.top - 8 - height);
  const left = Math.max(8, Math.min(rect.left, window.innerWidth - width - 8));
  node.style.top = `${top}px`;
  node.style.left = `${left}px`;
  anchor.setAttribute('aria-expanded', 'true');
  const buttons = [...node.querySelectorAll('.menu-item')];
  const outside = (event) => {
    if (!node.contains(event.target) && !anchor.contains(event.target)) closeMenu();
  };
  document.addEventListener('pointerdown', outside, true);
  window.addEventListener('resize', closeMenu);
  node.addEventListener('click', (event) => {
    const hit = event.target.closest('.menu-item');
    if (!hit) return;
    const item = items[Number(hit.dataset.index)];
    closeMenu();
    anchor.focus({ preventScroll: true });
    item.run();
  });
  node.addEventListener('keydown', (event) => {
    const at = buttons.indexOf(document.activeElement);
    if (event.key === 'ArrowDown') {
      event.preventDefault();
      buttons[(at + 1) % buttons.length].focus();
    } else if (event.key === 'ArrowUp') {
      event.preventDefault();
      buttons[(at - 1 + buttons.length) % buttons.length].focus();
    } else if (event.key === 'Home') {
      event.preventDefault();
      buttons[0].focus();
    } else if (event.key === 'End') {
      event.preventDefault();
      buttons[buttons.length - 1].focus();
    } else if (event.key === 'Tab') {
      closeMenu();
    }
  });
  openMenu = {
    node,
    anchor,
    release() {
      document.removeEventListener('pointerdown', outside, true);
      window.removeEventListener('resize', closeMenu);
    },
  };
  if (buttons.length) buttons[0].focus({ preventScroll: true });
}

export function installKeys({ onEscape, onSlash }) {
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') {
      if (openMenu) {
        const { anchor } = openMenu;
        closeMenu();
        anchor.focus({ preventScroll: true });
        event.preventDefault();
        return;
      }
      const top = layers[layers.length - 1];
      if (top) {
        event.preventDefault();
        top.dismiss();
        return;
      }
      if (onEscape) onEscape(event);
      return;
    }
    if (event.key === '/' && !event.ctrlKey && !event.metaKey && !event.altKey) {
      const target = event.target;
      const typing = target instanceof HTMLElement && (target.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(target.tagName));
      if (typing || layers.length) return;
      if (onSlash && onSlash()) event.preventDefault();
    }
  });
}

export function toast(message, tone = 'ok') {
  if (!toastHost) {
    toastHost = make(html`<div class="toasts" role="status" aria-live="polite"></div>`);
    document.body.append(toastHost);
  }
  const glyph = tone === 'bad' ? 'alert' : tone === 'info' ? 'info' : 'check-circle';
  const node = make(html`
    <div class="toast glass-strong ${tone}">
      ${icon(glyph, 18)}
      <span>${message}</span>
      <button type="button" class="toast-x" aria-label="Dismiss message">${icon('x', 14)}</button>
    </div>`);
  const leave = () => {
    if (!node.isConnected) return;
    node.classList.remove('in');
    setTimeout(() => node.remove(), 240);
  };
  node.querySelector('.toast-x').addEventListener('click', leave);
  toastHost.append(node);
  node.getBoundingClientRect();
  node.classList.add('in');
  setTimeout(leave, tone === 'bad' ? 7000 : 4200);
  while (toastHost.children.length > 4) toastHost.firstElementChild.remove();
}

export const prepareToasts = () => {
  if (toastHost) return;
  toastHost = make(html`<div class="toasts" role="status" aria-live="polite"></div>`);
  document.body.append(toastHost);
};

function setBusy(button, busy) {
  button.disabled = busy;
  button.classList.toggle('is-busy', busy);
}

export async function withBusy(button, task) {
  setBusy(button, true);
  try {
    return await task();
  } finally {
    if (button.isConnected) setBusy(button, false);
  }
}

export function confirmDialog({ title, body, confirmLabel = 'Confirm', cancelLabel = 'Cancel', tone = 'primary', phrase = '', phraseLabel = '', action = null }) {
  return new Promise((resolve) => {
    let settled = false;
    const layer = openLayer({ kind: 'dialog', label: title });
    const finish = (value) => {
      if (settled) return;
      settled = true;
      layer.locked = false;
      layer.close();
      resolve(value);
    };
    layer.dismiss = () => {
      if (!layer.locked) finish(false);
    };
    const danger = tone === 'danger';
    paint(layer.panel, html`
      <div class="dialog-body">
        <div class="dialog-icon ${danger ? 'bad' : ''}">${icon(danger ? 'alert' : 'help', 22)}</div>
        <h2 class="dialog-title">${title}</h2>
        <div class="dialog-text">${body}</div>
        ${phrase ? html`
          <label class="field">
            <span class="label">${phraseLabel}</span>
            <input class="input" data-phrase data-autofocus autocomplete="off" autocapitalize="off" spellcheck="false">
          </label>` : ''}
        <p class="form-error" role="alert" hidden></p>
      </div>
      <div class="dialog-actions">
        <button type="button" class="btn btn-ghost" data-cancel ${phrase ? '' : raw('data-autofocus')}>${cancelLabel}</button>
        <button type="button" class="btn ${danger ? 'btn-danger-solid' : 'btn-primary'}" data-confirm ${phrase ? raw('disabled') : ''}>${confirmLabel}</button>
      </div>`);
    const confirm = layer.panel.querySelector('[data-confirm]');
    const cancel = layer.panel.querySelector('[data-cancel]');
    const errorNode = layer.panel.querySelector('.form-error');
    const input = layer.panel.querySelector('[data-phrase]');
    if (input) {
      input.addEventListener('input', () => {
        confirm.disabled = input.value.trim().toLowerCase() !== phrase.toLowerCase();
      });
      input.addEventListener('keydown', (event) => {
        if (event.key === 'Enter' && !confirm.disabled) confirm.click();
      });
    }
    cancel.addEventListener('click', () => finish(false));
    confirm.addEventListener('click', async () => {
      if (!action) {
        finish(true);
        return;
      }
      errorNode.hidden = true;
      layer.locked = true;
      cancel.disabled = true;
      setBusy(confirm, true);
      try {
        await action();
        finish(true);
      } catch (error) {
        layer.locked = false;
        cancel.disabled = false;
        setBusy(confirm, false);
        errorNode.textContent = error.message || 'Something went wrong';
        errorNode.hidden = false;
      }
    });
    layer.focusFirst();
  });
}

export function formDialog({ title, sub = '', body, submitLabel = 'Save', size = 'md', onSubmit, onReady = null }) {
  const layer = openLayer({ kind: 'dialog', label: title, size });
  paint(layer.panel, html`
    <form class="dialog-form" novalidate>
      <header class="dialog-head">
        <div>
          <h2 class="dialog-title">${title}</h2>
          ${sub ? html`<p class="dialog-sub">${sub}</p>` : ''}
        </div>
        <button type="button" class="btn btn-ghost btn-icon btn-sm" data-close aria-label="Close">${icon('x', 16)}</button>
      </header>
      <div class="dialog-fields">${body}</div>
      <p class="form-error" role="alert" hidden></p>
      <footer class="dialog-actions">
        <button type="button" class="btn btn-ghost" data-close>Cancel</button>
        <button type="submit" class="btn btn-primary">${submitLabel}</button>
      </footer>
    </form>`);
  const form = layer.panel.querySelector('form');
  const submit = form.querySelector('[type="submit"]');
  const errorNode = form.querySelector('.form-error');
  on(form, 'click', '[data-close]', () => layer.dismiss());
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    if (layer.locked) return;
    errorNode.hidden = true;
    layer.locked = true;
    setBusy(submit, true);
    try {
      await onSubmit(form, layer);
      layer.locked = false;
      layer.close();
    } catch (error) {
      layer.locked = false;
      setBusy(submit, false);
      errorNode.textContent = error.message || 'Something went wrong';
      errorNode.hidden = false;
    }
  });
  if (onReady) onReady(form, layer);
  layer.focusFirst();
  return layer;
}

export const pageHead = ({ title, sub = '', actions = '' }) => html`
  <header class="page-head">
    <div class="page-head-text">
      <h1 class="page-title display">${title}</h1>
      ${sub ? html`<p class="page-sub">${sub}</p>` : ''}
    </div>
    ${actions ? html`<div class="page-actions">${actions}</div>` : ''}
  </header>`;

export const emptyState = ({ glyph = 'search', title, text = '', action = '' }) => html`
  <div class="empty">
    <span class="empty-icon">${icon(glyph, 24)}</span>
    <h3 class="empty-title">${title}</h3>
    ${text ? html`<p class="empty-text">${text}</p>` : ''}
    ${action}
  </div>`;

export const errorState = (message) => html`
  <div class="empty">
    <span class="empty-icon bad">${icon('alert', 24)}</span>
    <h3 class="empty-title">This did not load</h3>
    <p class="empty-text">${message}</p>
    <button type="button" class="btn btn-soft btn-sm" data-retry>${icon('refresh', 15)}Try again</button>
  </div>`;

export const switchField = ({ name, label, hint = '', checked = false }) => html`
  <label class="switch">
    <input type="checkbox" role="switch" name="${name}" ${checked ? raw('checked') : ''}>
    <span class="switch-track" aria-hidden="true"></span>
    <span class="switch-text"><strong>${label}</strong>${hint ? html`<small>${hint}</small>` : ''}</span>
  </label>`;

export const segmented = ({ name, label, options, value = '' }) => html`
  <fieldset class="field seg-field">
    <legend class="label">${label}</legend>
    <div class="seg">
      ${options.map(([key, text]) => html`
        <label class="seg-item">
          <input type="radio" name="${name}" value="${key}" ${String(key) === String(value) ? raw('checked') : ''}>
          <span>${text}</span>
        </label>`)}
    </div>
  </fieldset>`;

export const selectBox = ({ name, label, options, value = '', attrs = '' }) => html`
  <label class="fctl fselect">
    <span class="fcap">${label}</span>
    <select name="${name}" ${attrs}>
      ${options.map(([key, text]) => html`<option value="${key}" ${String(key) === String(value) ? raw('selected') : ''}>${text}</option>`)}
    </select>
    ${icon('chevron-down', 14)}
  </label>`;

function pageList(page, pages) {
  const keep = new Set([1, pages, page - 1, page, page + 1]);
  const list = [];
  let last = 0;
  for (let p = 1; p <= pages; p += 1) {
    if (!keep.has(p)) continue;
    if (p - last > 1) list.push(0);
    list.push(p);
    last = p;
  }
  return list;
}

export function pager({ page, size, total, sizes = [25, 50, 100] }) {
  const pages = Math.max(1, Math.ceil(total / size));
  const from = total ? (page - 1) * size + 1 : 0;
  const to = Math.min(total, page * size);
  return html`
    <div class="pager">
      <span class="pager-info">${fmtNum(from)} to ${fmtNum(to)} of ${fmtNum(total)}</span>
      ${sizes.length ? html`
        <label class="fctl fselect pager-size">
          <span class="fcap">Rows</span>
          <select data-size aria-label="Rows per page">
            ${sizes.map((option) => html`<option value="${option}" ${option === size ? raw('selected') : ''}>${option}</option>`)}
          </select>
          ${icon('chevron-down', 14)}
        </label>` : ''}
      <nav class="pager-nav" aria-label="Pages">
        <button type="button" class="pg" data-page="${page - 1}" aria-label="Previous page" ${page <= 1 ? raw('disabled') : ''}>${icon('chevron-left', 16)}</button>
        ${pageList(page, pages).map((p) => (p === 0
          ? html`<span class="pg-gap" aria-hidden="true">…</span>`
          : html`<button type="button" class="pg pg-num" data-page="${p}" ${p === page ? raw('aria-current="page"') : ''} aria-label="Page ${p}">${p}</button>`))}
        <span class="pg-now">Page ${page} of ${pages}</span>
        <button type="button" class="pg" data-page="${page + 1}" aria-label="Next page" ${page >= pages ? raw('disabled') : ''}>${icon('chevron-right', 16)}</button>
      </nav>
    </div>`;
}

export function createFilters({ fields, onChange, label = 'Filters' }) {
  const search = fields.find((field) => field.type === 'search');
  const rest = fields.filter((field) => field.type !== 'search');
  const moreId = nextId('filters');
  const control = (field) => (field.type === 'date'
    ? html`<label class="fctl fdate"><span class="fcap">${field.label}</span><input type="date" data-key="${field.key}"></label>`
    : html`
      <label class="fctl fselect">
        <span class="fcap">${field.label}</span>
        <select data-key="${field.key}">${field.options.map(([value, text]) => html`<option value="${value}">${text}</option>`)}</select>
        ${icon('chevron-down', 14)}
      </label>`);
  const node = make(html`
    <div class="filters-wrap">
      <div class="filters glass" role="search" aria-label="${label}">
        ${search ? html`
          <label class="fctl fsearch">
            ${icon('search', 16)}
            <input type="search" data-key="${search.key}" placeholder="${search.placeholder}" aria-label="${search.placeholder}" autocomplete="off" spellcheck="false">
            <kbd aria-hidden="true">/</kbd>
          </label>` : ''}
        ${rest.length ? html`
          <button type="button" class="btn btn-ghost btn-sm filters-toggle" aria-expanded="false" aria-controls="${moreId}">
            ${icon('filter', 15)}<span>Filters</span><span class="filters-count" hidden></span>
          </button>
          <div class="filters-more" id="${moreId}">${rest.map(control)}</div>` : ''}
      </div>
      <div class="filters-meta">
        <p class="result-count" aria-live="polite"></p>
        <div class="chips"></div>
      </div>
    </div>`);
  const bar = node.querySelector('.filters');
  const chips = node.querySelector('.chips');
  const count = node.querySelector('.result-count');
  const toggle = node.querySelector('.filters-toggle');
  const badge = node.querySelector('.filters-count');
  const controlFor = (key) => node.querySelector(`[data-key="${key}"]`);
  const chipFields = fields.filter((field) => field.chip !== false);

  const typed = debounce((key, value) => onChange({ [key]: value.trim() }, { typing: true }), 260);

  node.addEventListener('input', (event) => {
    const target = event.target;
    if (target.matches('input[type="search"]')) typed(target.dataset.key, target.value);
  });
  node.addEventListener('change', (event) => {
    const target = event.target;
    if (target.matches('select[data-key], input[type="date"]')) onChange({ [target.dataset.key]: target.value }, { typing: false });
  });
  node.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && event.target.matches('input[type="search"]') && event.target.value) {
      event.stopPropagation();
      event.target.value = '';
      typed.cancel();
      onChange({ [event.target.dataset.key]: '' }, { typing: true });
    }
  });
  if (toggle) {
    toggle.addEventListener('click', () => {
      const open = !bar.classList.contains('open');
      bar.classList.toggle('open', open);
      toggle.setAttribute('aria-expanded', String(open));
    });
  }
  on(chips, 'click', '[data-remove]', (event, hit) => {
    onChange({ [hit.dataset.remove]: '' }, { typing: false });
  });
  on(chips, 'click', '[data-clear]', () => {
    typed.cancel();
    onChange(Object.fromEntries(chipFields.map((field) => [field.key, ''])), { typing: false });
  });

  function display(field, value) {
    if (field.type === 'search') return `"${value}"`;
    if (field.type === 'date') return fmtDate(`${value}T12:00:00`);
    const match = (field.options || []).find(([key]) => String(key) === String(value));
    return match ? match[1] : value;
  }

  function sync(params) {
    let extra = 0;
    const active = [];
    fields.forEach((field) => {
      const value = params.get(field.key) || '';
      const input = controlFor(field.key);
      if (input && !(field.type === 'search' && document.activeElement === input) && input.value !== value) input.value = value;
      if (field.chip === false || !value) return;
      if (field.type !== 'search') extra += 1;
      active.push({ field, value });
    });
    if (badge) {
      badge.hidden = extra === 0;
      badge.textContent = String(extra);
    }
    paint(chips, active.length ? html`
      ${active.map(({ field, value }) => html`
        <span class="chip filter-chip">
          <span class="chip-key">${field.label || 'Search'}</span>
          <span class="chip-value">${display(field, value)}</span>
          <button type="button" data-remove="${field.key}" aria-label="Remove filter ${field.label || 'Search'}: ${display(field, value)}">${icon('x', 12)}</button>
        </span>`)}
      <button type="button" class="link-btn" data-clear>Clear all</button>` : '');
    return active.length;
  }

  return {
    node,
    sync,
    setCount(text) {
      count.textContent = text;
    },
    setOptions(key, options) {
      const field = fields.find((entry) => entry.key === key);
      const select = controlFor(key);
      if (!field || !select) return;
      field.options = options;
      const keep = select.value;
      paint(select, options.map(([value, text]) => html`<option value="${value}">${text}</option>`));
      select.value = options.some(([value]) => String(value) === keep) ? keep : '';
    },
    focusSearch() {
      const input = node.querySelector('input[type="search"]');
      if (!input) return false;
      input.focus();
      input.select();
      return true;
    },
  };
}

export function createTable({ columns, row, empty, onPage, onSize, label = '' }) {
  const node = make(html`
    <section class="card glass-strong table-card" aria-label="${label}">
      <div class="table-wrap">
        <table class="table">
          <thead><tr>${columns.map((column) => html`<th scope="col" class="${column.cls || ''}">${column.head || column.label}</th>`)}</tr></thead>
          <tbody></tbody>
        </table>
      </div>
      <div class="table-state" hidden></div>
      <footer class="table-foot" hidden></footer>
    </section>`);
  const wrap = node.querySelector('.table-wrap');
  const body = node.querySelector('tbody');
  const state = node.querySelector('.table-state');
  const foot = node.querySelector('.table-foot');
  let ticket = 0;
  let last = null;
  let rows = [];
  let total = 0;

  on(foot, 'click', '[data-page]', (event, hit) => {
    if (!hit.disabled) onPage(Number(hit.dataset.page));
  });
  foot.addEventListener('change', (event) => {
    if (event.target.matches('[data-size]')) onSize(Number(event.target.value));
  });
  on(state, 'click', '[data-retry]', () => {
    if (last) run(last.fetch, last.options);
  });

  function skeleton() {
    const widths = [62, 44, 36, 52, 40, 30, 48, 38, 42, 34];
    paint(body, Array.from({ length: 8 }, (unused, line) => html`
      <tr class="skeleton-row" aria-hidden="true">
        ${columns.map((column, index) => html`<td class="${column.cls || ''}"><span class="skeleton" style="width:${widths[(index + line) % widths.length]}%"></span></td>`)}
      </tr>`));
  }

  async function run(fetch, options = {}) {
    const { quiet = false, page = 1, size = 25 } = options;
    ticket += 1;
    const mine = ticket;
    last = { fetch, options };
    if (quiet && rows.length) {
      node.classList.add('is-stale');
    } else {
      wrap.hidden = false;
      state.hidden = true;
      foot.hidden = true;
      node.setAttribute('aria-busy', 'true');
      skeleton();
    }
    try {
      const result = await fetch();
      if (mine !== ticket) return null;
      rows = result.rows;
      total = result.total;
      node.classList.remove('is-stale');
      node.removeAttribute('aria-busy');
      if (!rows.length && page > 1) {
        onPage(1);
        return result;
      }
      if (!rows.length) {
        wrap.hidden = true;
        foot.hidden = true;
        state.hidden = false;
        paint(state, emptyState(empty()));
        return result;
      }
      wrap.hidden = false;
      state.hidden = true;
      paint(body, rows.map(row));
      foot.hidden = false;
      paint(foot, pager({ page, size, total }));
      return result;
    } catch (error) {
      if (mine !== ticket) return null;
      rows = [];
      total = 0;
      node.classList.remove('is-stale');
      node.removeAttribute('aria-busy');
      wrap.hidden = true;
      foot.hidden = true;
      state.hidden = false;
      paint(state, errorState(error.message || 'Something went wrong'));
      return null;
    }
  }

  return {
    node,
    body,
    state,
    run,
    get rows() {
      return rows;
    },
    get total() {
      return total;
    },
  };
}

export const avatar = (text, size = '') => html`<span class="avatar ${size}" aria-hidden="true">${text}</span>`;

export const badge = (text, tone = '') => html`<span class="badge ${tone}">${text}</span>`;

export const dot = (text, tone = 'ok') => html`<span class="dot-label ${tone}"><i aria-hidden="true"></i>${text}</span>`;
