import { api } from '../data.js';
import { html, raw, paint, on, fmtNum, plural, ago, fmtDateTime, clip, stamp } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, linkWith } from '../router.js';
import { pageHead, createFilters, createTable, confirmDialog, formDialog, toast, switchField, segmented, badge, nextId } from '../ui.js';
import { CONTENT_TYPES, CONTENT_TYPE_ONE } from '../labels.js';

const TYPE_KEYS = CONTENT_TYPES.map(([key]) => key);
const TYPE_OPTIONS = CONTENT_TYPES.map(([key, , one]) => [key, one]);
const SIZES = [25, 50, 100];

const TEXT_LABEL = {
  question: 'Question',
  date_idea: 'Idea',
  talk_card: 'Card text',
  sync: 'Prompt, if you want one',
};

const CATEGORY_HINT = {
  question: 'The category is optional and only used here, to keep things tidy.',
  date_idea: 'The category is the tag on the idea. The app uses Home, Outside and Far apart.',
  talk_card: 'The category is the deck. The app uses Fun, Deep, Dreams, Us and Far apart.',
  sync: 'The category is optional and only used here, to keep things tidy.',
};

const BULK_HINT = {
  question: 'One question per line.',
  date_idea: 'One idea per line.',
  talk_card: 'One card per line.',
  sync: 'One pair per line, with | between the two options. For example: Coffee | Tea',
};

const SUGGESTED = {
  question: [],
  date_idea: ['Home', 'Outside', 'Far apart'],
  talk_card: ['Fun', 'Deep', 'Dreams', 'Us', 'Far apart'],
  sync: [],
};

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search content' },
  { key: 'category', label: 'Category', options: [['', 'All']] },
  { key: 'active', label: 'State', options: [['', 'All'], ['yes', 'Active'], ['no', 'Switched off']] },
  { key: 'sort', label: 'Sort', chip: false, options: [['', 'App order'], ['new', 'Newest'], ['edited', 'Recently edited'], ['az', 'A to Z']] },
];

const COLUMNS = [
  { label: 'Entry' },
  { label: 'Type' },
  { label: 'Category' },
  { label: 'Order', cls: 'num' },
  { label: 'Updated' },
  { label: 'Active' },
  { label: 'Actions', head: html`<span class="sr-only">Actions</span>`, cls: 'cell-actions' },
];

const labelOf = (row) => (row.type === 'sync' ? `${row.option_a} or ${row.option_b}` : row.text);
const keyOf = (row) => (row.type === 'sync' ? `${row.option_a}|${row.option_b}` : row.text).trim().toLowerCase();

const appOrder = (a, b) => TYPE_KEYS.indexOf(a.type) - TYPE_KEYS.indexOf(b.type)
  || a.sort_order - b.sort_order
  || stamp(a.created_at) - stamp(b.created_at);

const SORTERS = {
  new: (a, b) => stamp(b.created_at) - stamp(a.created_at),
  edited: (a, b) => stamp(b.updated_at) - stamp(a.updated_at),
  az: (a, b) => labelOf(a).localeCompare(labelOf(b)),
};

const paging = (params) => ({
  page: Math.max(1, Number(params.get('page')) || 1),
  size: SIZES.includes(Number(params.get('size'))) ? Number(params.get('size')) : SIZES[0],
});

export function mount(host, ctx) {
  let params = route().params;
  let alive = true;
  let active = 0;
  let all = [];
  let loaded = false;

  paint(host, html`
    ${pageHead({
      title: 'Content',
      sub: 'Daily questions, date ideas, talk cards and In sync pairs used in the app.',
      actions: html`
        <button type="button" class="btn btn-ghost btn-sm" data-bulk>${icon('list', 15)}Bulk add</button>
        <button type="button" class="btn btn-primary btn-sm" data-add>${icon('plus', 15)}Add content</button>`,
    })}
    <nav class="tabs" aria-label="Filter by type"></nav>
    <div data-slot="filters"></div>
    <div data-slot="table"></div>`);

  const tabBar = host.querySelector('.tabs');

  const filters = createFilters({
    fields: FIELDS,
    label: 'Filter content',
    onChange: (changes, { typing }) => patch({ ...changes, page: '' }, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const typeOf = () => (TYPE_KEYS.includes(params.get('type')) ? params.get('type') : '');

  function passes(row, withType) {
    const needle = (params.get('q') || '').trim().toLowerCase();
    if (needle && !`${row.text} ${row.option_a} ${row.option_b} ${row.category}`.toLowerCase().includes(needle)) return false;
    const category = params.get('category') || '';
    if (category && row.category !== category) return false;
    const state = params.get('active') || '';
    if (state === 'yes' && !row.active) return false;
    if (state === 'no' && row.active) return false;
    return !withType || !typeOf() || row.type === typeOf();
  }

  const categoriesFor = (type) => [...new Set([
    ...(SUGGESTED[type] || []),
    ...all.filter((row) => !type || row.type === type).map((row) => row.category).filter(Boolean),
  ])];

  const nextOrder = (type) => all.filter((row) => row.type === type).reduce((top, row) => Math.max(top, Number(row.sort_order) || 0), 0) + 10;

  function renderTabs() {
    const pool = all.filter((row) => passes(row, false));
    const current = typeOf();
    const tabs = [['', 'All', pool.length], ...CONTENT_TYPES.map(([key, label]) => [key, label, pool.filter((row) => row.type === key).length])];
    paint(tabBar, tabs.map(([key, label, count]) => html`
      <a class="tab" href="${linkWith({ type: key, category: '', page: '' })}" ${current === key ? raw('aria-current="true"') : ''}>
        ${label}<span class="tab-count">${loaded ? fmtNum(count) : ''}</span>
      </a>`));
  }

  function syncCategories() {
    const type = typeOf();
    const names = [...new Set(all.filter((row) => !type || row.type === type).map((row) => row.category).filter(Boolean))]
      .sort((a, b) => a.localeCompare(b));
    filters.setOptions('category', [['', 'All'], ...names.map((name) => [name, name])]);
    active = filters.sync(params);
  }

  const rowHtml = (row) => {
    const label = clip(labelOf(row), 70);
    return html`
      <tr data-id="${row.id}" class="${row.active ? '' : 'is-off'}">
        <td class="cell-main">
          <button type="button" class="cell-text" data-edit="${row.id}">
            ${row.type === 'sync'
              ? html`<span class="pair"><span>${row.option_a}</span><em>or</em><span>${row.option_b}</span></span>`
              : html`<span class="content-text">${row.text}</span>`}
          </button>
        </td>
        <td data-label="Type">${badge(CONTENT_TYPE_ONE[row.type] || row.type, 'mute')}</td>
        <td data-label="Category">${row.category || html`<span class="muted">None</span>`}</td>
        <td data-label="Order" class="num">${fmtNum(row.sort_order)}</td>
        <td data-label="Updated"><span title="${fmtDateTime(row.updated_at)}">${ago(row.updated_at)}</span></td>
        <td data-label="Active">
          <label class="switch compact">
            <input type="checkbox" role="switch" data-toggle="${row.id}" aria-label="Active: ${label}" ${row.active ? raw('checked') : ''}>
            <span class="switch-track" aria-hidden="true"></span>
          </label>
        </td>
        <td class="cell-actions">
          <button type="button" class="icon-btn" data-edit="${row.id}" aria-label="Edit: ${label}">${icon('edit', 15)}</button>
          <button type="button" class="icon-btn danger" data-delete="${row.id}" aria-label="Delete: ${label}">${icon('trash', 15)}</button>
        </td>
      </tr>`;
  };

  const table = createTable({
    columns: COLUMNS,
    label: 'Content',
    row: rowHtml,
    empty: () => (all.length
      ? {
        glyph: 'layers',
        title: 'Nothing matches these filters',
        text: 'Try a different search, another type or clear the filters.',
        action: html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>`,
      }
      : {
        glyph: 'layers',
        title: 'No content yet',
        text: 'Add the first daily question, date idea, talk card or In sync pair.',
        action: html`<button type="button" class="btn btn-soft btn-sm" data-add>${icon('plus', 15)}Add content</button>`,
      }),
    onPage: (page) => patch({ page: page > 1 ? page : '' }),
    onSize: (size) => patch({ size: size === SIZES[0] ? '' : size, page: '' }),
  });
  host.querySelector('[data-slot="table"]').replaceWith(table.node);

  function load({ quiet = false, reload = false } = {}) {
    const { page, size } = paging(params);
    let fresh = reload;
    return table.run(async () => {
      try {
        if (!loaded || fresh) {
          all = await api.content();
          loaded = true;
          fresh = false;
        }
      } catch (error) {
        filters.setCount('');
        throw error;
      }
      if (!alive) return { rows: [], total: 0 };
      const shown = all.filter((row) => passes(row, true)).sort(SORTERS[params.get('sort') || ''] || appOrder);
      renderTabs();
      syncCategories();
      const narrowed = active > 0 || Boolean(typeOf());
      filters.setCount(narrowed ? plural(shown.length, 'entry matches', 'entries match') : plural(shown.length, 'entry', 'entries'));
      return { rows: shown.slice((page - 1) * size, page * size), total: shown.length };
    }, { quiet, page, size });
  }

  function readForm(form, draft) {
    const type = form.elements.type.value;
    const sync = type === 'sync';
    const first = form.elements.option_a.value.trim();
    const second = form.elements.option_b.value.trim();
    let text = form.elements.text.value.trim();
    if (sync) {
      if (!first || !second) throw new Error('Add both options.');
      if (!text) text = `${first} or ${second}?`;
    } else if (!text) {
      throw new Error('Add the text.');
    }
    const value = {
      type,
      text,
      option_a: sync ? first : '',
      option_b: sync ? second : '',
      category: form.elements.category.value.trim(),
      sort_order: Math.round(Number(form.elements.sort_order.value) || 0),
      active: form.elements.active.checked,
    };
    if (draft.id) value.id = draft.id;
    return value;
  }

  function wireType(form, { onType = null } = {}) {
    const apply = (changed) => {
      const type = form.elements.type.value;
      const options = form.querySelector('[data-part="options"]');
      if (options) options.hidden = type !== 'sync';
      const textLabel = form.querySelector('[data-text-label]');
      if (textLabel) textLabel.textContent = TEXT_LABEL[type];
      const hint = form.querySelector('[data-category-hint]');
      if (hint) hint.textContent = CATEGORY_HINT[type];
      const linesHint = form.querySelector('[data-lines-hint]');
      if (linesHint) linesHint.textContent = BULK_HINT[type];
      paint(form.querySelector('datalist'), categoriesFor(type).map((name) => html`<option value="${name}"></option>`));
      if (changed && onType) onType(type);
    };
    form.addEventListener('change', (event) => {
      if (event.target.name === 'type') apply(true);
    });
    apply(false);
  }

  function openForm(row) {
    const isNew = !row;
    const startType = typeOf() || 'question';
    const draft = row
      ? { ...row }
      : { type: startType, text: '', option_a: '', option_b: '', category: '', sort_order: nextOrder(startType), active: true };
    const listId = nextId('content-categories');
    formDialog({
      title: isNew ? 'Add content' : 'Edit content',
      sub: isNew ? 'People get it the next time they open the app.' : '',
      submitLabel: isNew ? 'Add' : 'Save changes',
      body: html`
        ${segmented({ name: 'type', label: 'Type', options: TYPE_OPTIONS, value: draft.type })}
        <label class="field">
          <span class="label" data-text-label></span>
          <textarea class="textarea short" name="text" rows="3" maxlength="300" data-autofocus>${draft.text}</textarea>
        </label>
        <div class="field-row" data-part="options">
          <label class="field">
            <span class="label">First option</span>
            <input class="input" name="option_a" value="${draft.option_a}" maxlength="60">
          </label>
          <label class="field">
            <span class="label">Second option</span>
            <input class="input" name="option_b" value="${draft.option_b}" maxlength="60">
          </label>
        </div>
        <div class="field-row">
          <label class="field">
            <span class="label">Category</span>
            <input class="input" name="category" value="${draft.category}" maxlength="40" list="${listId}" autocomplete="off">
            <datalist id="${listId}"></datalist>
          </label>
          <label class="field">
            <span class="label">Sort order</span>
            <input class="input" name="sort_order" type="number" step="1" inputmode="numeric" value="${draft.sort_order}">
          </label>
        </div>
        <p class="hint" data-category-hint></p>
        ${switchField({ name: 'active', label: 'Active', hint: 'Only active entries are used in the app', checked: draft.active })}`,
      onReady(form) {
        const order = form.elements.sort_order;
        order.addEventListener('input', () => {
          form.dataset.orderTouched = 'yes';
        });
        wireType(form, {
          onType(type) {
            if (isNew && !form.dataset.orderTouched) order.value = String(nextOrder(type));
          },
        });
      },
      async onSubmit(form) {
        const saved = await api.saveContent(readForm(form, draft));
        const index = all.findIndex((entry) => entry.id === saved.id);
        if (index === -1) all.push(saved);
        else all[index] = saved;
        toast(isNew ? 'Added to the app' : 'Changes saved');
        load({ quiet: true });
        ctx.refresh();
      },
    });
  }

  function parseBulk(form, strict) {
    const type = form.elements.type.value;
    const category = form.elements.category.value.trim();
    const known = new Set(all.filter((row) => row.type === type).map(keyOf));
    let order = nextOrder(type);
    const rows = [];
    let skipped = 0;
    let broken = 0;
    form.elements.lines.value.split(/\r?\n/).forEach((line, index) => {
      const text = line.trim();
      if (!text) return;
      let row = { type, text, option_a: '', option_b: '' };
      if (type === 'sync') {
        const parts = text.split('|').map((part) => part.trim());
        if (parts.length !== 2 || !parts[0] || !parts[1]) {
          if (strict) throw new Error(`Line ${index + 1} needs two options with | between them.`);
          broken += 1;
          return;
        }
        row = { type, text: `${parts[0]} or ${parts[1]}?`, option_a: parts[0], option_b: parts[1] };
      }
      const key = keyOf(row);
      if (known.has(key)) {
        skipped += 1;
        return;
      }
      known.add(key);
      rows.push({ ...row, category, active: true, sort_order: order });
      order += 10;
    });
    return { rows, skipped, broken };
  }

  function openBulk() {
    const listId = nextId('bulk-categories');
    formDialog({
      title: 'Bulk add',
      sub: 'Paste a list. Anything that is already there is skipped.',
      submitLabel: 'Add entries',
      size: 'lg',
      body: html`
        ${segmented({ name: 'type', label: 'Type', options: TYPE_OPTIONS, value: typeOf() || 'question' })}
        <label class="field">
          <span class="label">Category for all of them</span>
          <input class="input" name="category" maxlength="40" list="${listId}" autocomplete="off">
          <datalist id="${listId}"></datalist>
          <small class="hint" data-category-hint></small>
        </label>
        <label class="field">
          <span class="label">Entries</span>
          <textarea class="textarea" name="lines" rows="9" data-autofocus></textarea>
          <small class="hint" data-lines-hint></small>
        </label>
        <p class="bulk-count" aria-live="polite"></p>`,
      onReady(form) {
        const count = form.querySelector('.bulk-count');
        const tally = () => {
          const { rows, skipped, broken } = parseBulk(form, false);
          const parts = [plural(rows.length, 'entry ready to add', 'entries ready to add')];
          if (skipped) parts.push(`${fmtNum(skipped)} already there`);
          if (broken) parts.push(`${fmtNum(broken)} to fix`);
          count.textContent = parts.join(' · ');
        };
        form.addEventListener('input', tally);
        form.addEventListener('change', tally);
        wireType(form);
        tally();
      },
      async onSubmit(form) {
        const { rows, skipped } = parseBulk(form, true);
        if (!rows.length) throw new Error(skipped ? 'Every line is already there.' : 'Paste at least one line.');
        const added = await api.addContent(rows);
        toast(skipped
          ? `${plural(added, 'entry', 'entries')} added, ${fmtNum(skipped)} skipped`
          : `${plural(added, 'entry', 'entries')} added`);
        load({ quiet: true, reload: true });
        ctx.refresh();
      },
    });
  }

  async function remove(row) {
    const done = await confirmDialog({
      title: `Delete this ${(CONTENT_TYPE_ONE[row.type] || 'entry').toLowerCase()}?`,
      body: `"${clip(labelOf(row), 140)}" is removed from the app. To hide it for a while, switch it off instead.`,
      confirmLabel: 'Delete',
      tone: 'danger',
      action: () => api.deleteContent(row),
    });
    if (!done || !alive) return;
    all = all.filter((entry) => entry.id !== row.id);
    toast('Deleted');
    load({ quiet: true });
    ctx.refresh();
  }

  const find = (id) => all.find((entry) => entry.id === id);

  on(host, 'click', '[data-add]', () => openForm(null));
  on(host, 'click', '[data-bulk]', () => openBulk());
  on(host, 'click', '[data-clear-all]', () => patch({ q: '', category: '', active: '', type: '', page: '' }));
  on(table.body, 'click', '[data-edit]', (event, hit) => {
    const row = find(hit.dataset.edit);
    if (row) openForm(row);
  });
  on(table.body, 'click', '[data-delete]', (event, hit) => {
    const row = find(hit.dataset.delete);
    if (row) remove(row);
  });
  on(table.body, 'click', 'tr[data-id]', (event, line) => {
    if (event.target.closest('a, button, input, label')) return;
    const row = find(line.dataset.id);
    if (row) openForm(row);
  });
  on(table.body, 'change', '[data-toggle]', async (event, input) => {
    const row = find(input.dataset.toggle);
    if (!row) return;
    const next = input.checked;
    input.disabled = true;
    try {
      const saved = await api.saveContent({ ...row, active: next });
      if (!alive) return;
      Object.assign(row, saved);
      toast(next ? 'Switched on' : 'Switched off');
      load({ quiet: true });
      ctx.refresh();
    } catch (error) {
      input.checked = !next;
      input.disabled = false;
      toast(error.message || 'That did not save', 'bad');
    }
  });

  function update(next) {
    params = next;
    active = filters.sync(params);
    load({ quiet: true });
  }

  active = filters.sync(params);
  renderTabs();
  load();

  return {
    update,
    destroy() {
      alive = false;
    },
  };
}
