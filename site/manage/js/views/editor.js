import { html, raw, paint, on, plural } from '../util.js';
import { icon } from '../icons.js';
import { route, patch, linkWith, setGuard, clearGuard } from '../router.js';
import { pageHead, createFilters, confirmDialog, toast, withBusy, emptyState, errorState } from '../ui.js';

export function createEditor(host, ctx, config) {
  let params = route().params;
  let alive = true;
  let active = 0;
  let rows = [];
  let loaded = false;
  let failed = '';
  let editId = '';
  let draft = null;
  let isNew = false;
  let dirty = false;

  host.classList.add('editor-view');
  paint(host, html`
    ${pageHead({
      title: config.title,
      sub: config.sub,
      actions: html`<a class="btn btn-primary btn-sm" href="${linkWith({ edit: 'new' })}" data-new>${icon('plus', 15)}${config.newLabel}</a>`,
    })}
    <div data-slot="filters"></div>
    <div class="split" data-open="false">
      <section class="split-list card glass-strong" aria-label="${config.title}">
        <ul class="items"></ul>
        <div class="split-state" hidden></div>
      </section>
      <section class="split-pane card glass-strong" aria-label="Editor"></section>
    </div>`);

  const split = host.querySelector('.split');
  const list = host.querySelector('.items');
  const state = host.querySelector('.split-state');
  const pane = host.querySelector('.split-pane');

  const filters = createFilters({
    fields: config.fields,
    label: `Filter ${config.noun.many}`,
    onChange: (changes, { typing }) => patch(changes, { replace: typing }),
  });
  host.querySelector('[data-slot="filters"]').replaceWith(filters.node);

  const visible = () => rows.filter((row) => config.match(row, params)).sort(config.order);

  function setDirty(value) {
    dirty = value;
    const pill = pane.querySelector('.dirty-pill');
    if (pill) pill.hidden = !value;
    if (!value) {
      clearGuard();
      return;
    }
    setGuard({
      dirty: () => dirty,
      blocks: (next, current) => dirty && (next.path !== current.path || (next.params.get('edit') || '') !== (current.params.get('edit') || '')),
      ask: async () => {
        const leave = await confirmDialog({
          title: 'Discard your changes?',
          body: 'What you typed here has not been saved.',
          confirmLabel: 'Discard changes',
          cancelLabel: 'Keep editing',
          tone: 'danger',
        });
        if (leave) dirty = false;
        return leave;
      },
    });
  }

  function renderList() {
    if (!loaded) return;
    const shown = visible();
    filters.setCount(active ? plural(shown.length, `${config.noun.one} matches`, `${config.noun.many} match`) : plural(shown.length, config.noun.one, config.noun.many));
    if (!shown.length) {
      list.hidden = true;
      state.hidden = false;
      paint(state, emptyState(active
        ? {
          glyph: config.glyph,
          title: `No ${config.noun.many} match these filters`,
          text: 'Try a different search or clear the filters.',
          action: html`<button type="button" class="btn btn-soft btn-sm" data-clear-all>Clear filters</button>`,
        }
        : {
          glyph: config.glyph,
          title: `No ${config.noun.many} yet`,
          text: config.emptyText,
          action: html`<a class="btn btn-soft btn-sm" href="${linkWith({ edit: 'new' })}">${icon('plus', 15)}${config.newLabel}</a>`,
        }));
      return;
    }
    list.hidden = false;
    state.hidden = true;
    paint(list, shown.map((row) => html`
      <li>
        <a class="item ${String(config.idOf(row)) === editId ? 'is-open' : ''}" href="${linkWith({ edit: config.idOf(row) })}" ${String(config.idOf(row)) === editId ? raw('aria-current="true"') : ''}>
          ${config.item(row)}
        </a>
      </li>`));
  }

  function renderPlaceholder() {
    paint(pane, html`
      <div class="pane-empty">
        ${emptyState({
          glyph: config.glyph,
          title: config.placeholderTitle,
          text: config.placeholderText,
          action: html`<a class="btn btn-soft btn-sm" href="${linkWith({ edit: 'new' })}">${icon('plus', 15)}${config.newLabel}</a>`,
        })}
      </div>`);
  }

  function refreshPreview() {
    const form = pane.querySelector('form.editor');
    const target = pane.querySelector('[data-preview]');
    if (!form || !target) return;
    paint(target, config.preview(config.read(form, draft, { isNew, rows, strict: false })));
  }

  function renderEditor() {
    paint(pane, html`
      <form class="editor" novalidate>
        <header class="editor-head">
          <a class="btn btn-ghost btn-icon btn-sm editor-back" href="${linkWith({ edit: '' })}" aria-label="Back to the list">${icon('arrow-left', 16)}</a>
          <h2>${isNew ? config.newLabel : config.editLabel}</h2>
          <span class="badge warn dirty-pill" hidden>Unsaved changes</span>
        </header>
        <div class="editor-fields">${config.form(draft, { isNew, rows })}</div>
        <section class="editor-preview" aria-label="Preview">
          <h3>${config.previewLabel}</h3>
          <div data-preview></div>
        </section>
        <p class="form-error" role="alert" hidden></p>
        <footer class="editor-foot">
          ${isNew ? '' : html`<button type="button" class="btn btn-danger btn-sm" data-delete>${icon('trash', 15)}Delete</button>`}
          <span class="spacer"></span>
          <button type="button" class="btn btn-ghost btn-sm" data-discard>${isNew ? 'Cancel' : 'Discard'}</button>
          <button type="submit" class="btn btn-primary btn-sm">${icon('check', 15)}${isNew ? config.createLabel : 'Save changes'}</button>
        </footer>
      </form>`);
    setDirty(false);
    refreshPreview();
  }

  function syncEditor({ force = false } = {}) {
    const id = params.get('edit') || '';
    split.dataset.open = String(Boolean(id));
    host.classList.toggle('has-open', Boolean(id));
    if (id === editId && !force) return;
    editId = id;
    renderList();
    if (!id) {
      draft = null;
      setDirty(false);
      renderPlaceholder();
      return;
    }
    if (!loaded) {
      paint(pane, failed
        ? errorState(failed)
        : html`<div class="pane-loading" aria-busy="true">${Array.from({ length: 5 }, () => html`<span class="skeleton block" style="height:46px;margin-bottom:16px"></span>`)}</div>`);
      return;
    }
    if (id === 'new') {
      isNew = true;
      draft = config.blank(rows);
      renderEditor();
      const first = pane.querySelector('[data-autofocus]');
      if (first && window.matchMedia('(min-width: 900px)').matches) first.focus({ preventScroll: true });
      return;
    }
    const row = rows.find((entry) => String(config.idOf(entry)) === id);
    if (!row) {
      draft = null;
      setDirty(false);
      paint(pane, html`
        <div class="pane-empty">
          ${emptyState({
            glyph: config.glyph,
            title: `This ${config.noun.one} is gone`,
            text: 'It may have been deleted by another admin.',
            action: html`<a class="btn btn-soft btn-sm" href="${linkWith({ edit: '' })}">Back to the list</a>`,
          })}
        </div>`);
      return;
    }
    isNew = false;
    draft = structuredClone(row);
    renderEditor();
  }

  async function load() {
    failed = '';
    list.hidden = false;
    state.hidden = true;
    paint(list, Array.from({ length: 6 }, () => html`
      <li class="item skeleton-item" aria-hidden="true">
        <span class="skeleton" style="width:64%;height:14px"></span>
        <span class="skeleton" style="width:88%;height:12px"></span>
        <span class="skeleton" style="width:40%;height:20px"></span>
      </li>`));
    try {
      const result = await config.load();
      if (!alive) return;
      rows = result;
      loaded = true;
      if (config.options) {
        Object.entries(config.options(rows)).forEach(([key, options]) => filters.setOptions(key, options));
        active = filters.sync(params);
      }
      renderList();
      syncEditor({ force: true });
    } catch (error) {
      if (!alive) return;
      failed = error.message || 'Something went wrong';
      list.hidden = true;
      state.hidden = false;
      filters.setCount('');
      paint(state, errorState(failed));
      if (params.get('edit')) paint(pane, errorState(failed));
    }
  }

  async function save(form) {
    const errorNode = form.querySelector('.form-error');
    errorNode.hidden = true;
    let value;
    try {
      value = config.read(form, draft, { isNew, rows, strict: true });
    } catch (error) {
      errorNode.textContent = error.message;
      errorNode.hidden = false;
      return;
    }
    await withBusy(form.querySelector('[type="submit"]'), async () => {
      try {
        const saved = await config.save(value, isNew);
        if (!alive) return;
        const id = String(config.idOf(saved));
        const index = rows.findIndex((entry) => String(config.idOf(entry)) === id);
        if (index === -1) rows.push(saved);
        else rows[index] = saved;
        if (config.options) Object.entries(config.options(rows)).forEach(([key, options]) => filters.setOptions(key, options));
        setDirty(false);
        toast(isNew ? config.createdText : 'Changes saved');
        ctx.refresh();
        if (isNew) {
          editId = '';
          patch({ edit: id }, { replace: true });
        } else {
          syncEditor({ force: true });
        }
      } catch (error) {
        errorNode.textContent = error.message || 'Something went wrong';
        errorNode.hidden = false;
      }
    });
  }

  async function remove() {
    if (!draft || isNew) return;
    const row = rows.find((entry) => String(config.idOf(entry)) === editId);
    if (!row) return;
    const done = await confirmDialog({
      title: `Delete this ${config.noun.one}?`,
      body: config.removeText(row),
      confirmLabel: 'Delete',
      tone: 'danger',
      action: () => config.remove(row),
    });
    if (!done || !alive) return;
    rows = rows.filter((entry) => entry !== row);
    setDirty(false);
    toast(config.removedText);
    ctx.refresh();
    patch({ edit: '' }, { replace: true });
  }

  on(pane, 'submit', 'form.editor', (event, form) => {
    event.preventDefault();
    save(form);
  });
  on(pane, 'input', 'form.editor', (event, form) => {
    if (config.onInput) config.onInput(form, event, { isNew });
    setDirty(true);
    refreshPreview();
  });
  on(pane, 'change', 'form.editor', () => {
    setDirty(true);
    refreshPreview();
  });
  on(pane, 'click', '[data-delete]', () => remove());
  on(pane, 'click', '[data-discard]', () => {
    if (isNew || !dirty) {
      patch({ edit: '' });
      return;
    }
    syncEditor({ force: true });
  });
  on(host, 'click', '[data-retry]', () => load());
  on(host, 'click', '[data-clear-all]', () => patch(Object.fromEntries(config.fields.filter((field) => field.chip !== false).map((field) => [field.key, '']))));

  function update(next) {
    params = next;
    active = filters.sync(params);
    renderList();
    syncEditor();
  }

  active = filters.sync(params);
  renderPlaceholder();
  syncEditor({ force: true });
  load();

  return {
    update,
    destroy() {
      alive = false;
      clearGuard();
      host.classList.remove('editor-view', 'has-open');
    },
  };
}
