import { api } from '../data.js';
import { html, raw, slugify, clip, ago } from '../util.js';
import { icon } from '../icons.js';
import { badge, switchField, nextId } from '../ui.js';
import { createEditor } from './editor.js';

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search help articles' },
  { key: 'category', label: 'Category', options: [['', 'All']] },
  { key: 'published', label: 'Visibility', options: [['', 'All'], ['yes', 'Published'], ['no', 'Hidden']] },
];

const categoriesOf = (rows) => [...new Set(rows.map((row) => row.category).filter(Boolean))].sort((a, b) => a.localeCompare(b));

function match(row, params) {
  const needle = (params.get('q') || '').trim().toLowerCase();
  if (needle && !`${row.title} ${row.body} ${row.id}`.toLowerCase().includes(needle)) return false;
  const category = params.get('category') || '';
  if (category && row.category !== category) return false;
  const published = params.get('published') || '';
  if (published === 'yes' && !row.published) return false;
  if (published === 'no' && row.published) return false;
  return true;
}

export function mount(host, ctx) {
  return createEditor(host, ctx, {
    title: 'Help articles',
    sub: 'Answers shown in the app and on the support portal.',
    noun: { one: 'article', many: 'articles' },
    glyph: 'book',
    newLabel: 'New article',
    editLabel: 'Edit article',
    createLabel: 'Publish article',
    createdText: 'The article was added',
    removedText: 'The article was deleted',
    emptyText: 'Write the first answer people can find on their own.',
    placeholderTitle: 'Pick an article to edit',
    placeholderText: 'Or write a new one. Changes show in the app and on the support portal as soon as you save.',
    previewLabel: 'How it looks on the support portal',
    fields: FIELDS,
    match,
    order: (a, b) => a.sort_order - b.sort_order || a.title.localeCompare(b.title),
    idOf: (row) => row.id,
    load: () => api.articles(),
    options: (rows) => ({ category: [['', 'All'], ...categoriesOf(rows).map((name) => [name, name])] }),
    item: (row) => html`
      <strong class="item-title">${row.title || 'Untitled'}</strong>
      <span class="item-text">${clip(row.body, 120)}</span>
      <span class="item-meta">
        ${badge(row.category || 'No category', 'mute')}
        ${row.published ? badge('Published', 'ok') : badge('Hidden', 'warn')}
        <small>Updated ${ago(row.updated_at).toLowerCase()}</small>
      </span>`,
    blank: (rows) => ({
      id: '',
      title: '',
      body: '',
      category: categoriesOf(rows)[0] || 'Getting started',
      sort_order: rows.reduce((top, row) => Math.max(top, Number(row.sort_order) || 0), 0) + 10,
      published: true,
    }),
    form(draft, { isNew, rows }) {
      const listId = nextId('categories');
      return html`
        <label class="field">
          <span class="label">Title</span>
          <input class="input" name="title" value="${draft.title}" maxlength="140" placeholder="A question people ask" data-autofocus>
        </label>
        <label class="field">
          <span class="label">Answer</span>
          <textarea class="textarea" name="body" rows="8" placeholder="A short, plain answer">${draft.body}</textarea>
          <small class="hint">Plain text. Leave a blank line to start a new paragraph.</small>
        </label>
        <div class="field-row">
          <label class="field">
            <span class="label">Category</span>
            <input class="input" name="category" value="${draft.category}" maxlength="60" list="${listId}" autocomplete="off">
            <datalist id="${listId}">${categoriesOf(rows).map((name) => html`<option value="${name}"></option>`)}</datalist>
          </label>
          <label class="field">
            <span class="label">Sort order</span>
            <input class="input" name="sort_order" type="number" step="1" inputmode="numeric" value="${draft.sort_order}">
            <small class="hint">Lower numbers show first.</small>
          </label>
        </div>
        <label class="field">
          <span class="label">Article ID</span>
          <input class="input mono" name="id" value="${draft.id}" maxlength="48" autocomplete="off" autocapitalize="off" spellcheck="false" ${isNew ? '' : raw('readonly')}>
          <small class="hint">${isNew ? 'Used in links. Lowercase letters, numbers and dashes.' : 'Used in links, so it stays the same.'}</small>
        </label>
        ${switchField({ name: 'published', label: 'Published', hint: 'Shown in the app and on the support portal', checked: draft.published })}
        ${isNew ? '' : html`<a class="text-link" href="../support/#a=${encodeURIComponent(draft.id)}" target="_blank" rel="noopener">${icon('external', 14)}View on the support portal</a>`}`;
    },
    onInput(form, event, { isNew }) {
      if (!isNew) return;
      const id = form.elements.id;
      if (event.target === id) {
        form.dataset.touched = id.value ? 'yes' : '';
        return;
      }
      if (event.target === form.elements.title && !form.dataset.touched) id.value = slugify(form.elements.title.value);
    },
    read(form, draft, { isNew, rows, strict }) {
      const value = {
        id: isNew ? slugify(form.elements.id.value) : draft.id,
        title: form.elements.title.value.trim(),
        body: form.elements.body.value.trim(),
        category: form.elements.category.value.trim() || 'Getting started',
        sort_order: Math.round(Number(form.elements.sort_order.value) || 0),
        published: form.elements.published.checked,
      };
      if (strict) {
        if (!value.title) throw new Error('Add a title.');
        if (!value.body) throw new Error('Write the answer.');
        if (!value.id) throw new Error('Add an article ID.');
        if (isNew && rows.some((row) => row.id === value.id)) throw new Error('Another article already uses this ID.');
      }
      return value;
    },
    preview: (value) => html`
      <div class="preview-article">
        <p class="preview-q">${icon('chevron-down', 16)}<strong>${value.title || 'Your title shows here'}</strong></p>
        <p class="preview-a">${value.body || 'The answer shows here.'}</p>
        <p class="preview-tags">${badge(value.category, 'mute')}${value.published ? '' : badge('Hidden from people', 'warn')}</p>
      </div>`,
    save: (value, isNew) => api.saveArticle(value, isNew),
    remove: (row) => api.deleteArticle(row),
    removeText: (row) => `"${row.title}" disappears from the app and the support portal straight away. This cannot be undone.`,
  });
}
