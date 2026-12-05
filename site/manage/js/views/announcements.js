import { api } from '../data.js';
import { html, clip, fmtDate, stamp } from '../util.js';
import { icon } from '../icons.js';
import { badge, dot, switchField, segmented } from '../ui.js';
import { createEditor } from './editor.js';
import { LEVELS, LEVEL_TONE, LEVEL_ICON, AUDIENCES, AUDIENCE_LABEL } from '../labels.js';

const LEVEL_LABEL = Object.fromEntries(LEVELS);

const AUDIENCE_HINT = {
  all: 'Everyone who opens the app sees this.',
  paired: 'Only people connected with a partner see this.',
  solo: 'Only people who have not connected with a partner yet see this.',
};

const FIELDS = [
  { key: 'q', type: 'search', placeholder: 'Search announcements' },
  { key: 'level', label: 'Level', options: [['', 'All'], ...LEVELS] },
  { key: 'audience', label: 'Audience', options: [['', 'All'], ...AUDIENCES] },
  { key: 'active', label: 'Showing', options: [['', 'All'], ['yes', 'Showing now'], ['no', 'Switched off']] },
];

function match(row, params) {
  const needle = (params.get('q') || '').trim().toLowerCase();
  if (needle && !`${row.title} ${row.body}`.toLowerCase().includes(needle)) return false;
  const level = params.get('level') || '';
  if (level && row.level !== level) return false;
  const audience = params.get('audience') || '';
  if (audience && row.audience !== audience) return false;
  const active = params.get('active') || '';
  if (active === 'yes' && !row.active) return false;
  if (active === 'no' && row.active) return false;
  return true;
}

export function mount(host, ctx) {
  return createEditor(host, ctx, {
    title: 'Announcements',
    sub: 'Short notices shown at the top of the app.',
    noun: { one: 'announcement', many: 'announcements' },
    glyph: 'megaphone',
    newLabel: 'New announcement',
    editLabel: 'Edit announcement',
    createLabel: 'Post announcement',
    createdText: 'The announcement was posted',
    removedText: 'The announcement was deleted',
    emptyText: 'Tell people about something new or something to expect.',
    placeholderTitle: 'Pick an announcement to edit',
    placeholderText: 'Or write a new one. People see it the next time they open the app.',
    previewLabel: 'How it looks in the app',
    fields: FIELDS,
    match,
    order: (a, b) => stamp(b.created_at) - stamp(a.created_at),
    idOf: (row) => row.id,
    load: () => api.announcements(),
    item: (row) => html`
      <strong class="item-title">${row.title || 'Untitled'}</strong>
      <span class="item-text">${clip(row.body, 120)}</span>
      <span class="item-meta">
        ${badge(LEVEL_LABEL[row.level] || row.level, LEVEL_TONE[row.level] || 'mute')}
        ${badge(AUDIENCE_LABEL[row.audience] || row.audience, 'mute')}
        ${row.active ? dot('Showing now', 'ok') : dot('Switched off', 'mute')}
        <small>${fmtDate(row.created_at)}</small>
      </span>`,
    blank: () => ({ title: '', body: '', level: 'info', audience: 'all', active: true }),
    form: (draft) => html`
      <label class="field">
        <span class="label">Title</span>
        <input class="input" name="title" value="${draft.title}" maxlength="90" placeholder="What is new" data-autofocus>
      </label>
      <label class="field">
        <span class="label">Message</span>
        <textarea class="textarea" name="body" rows="4" maxlength="400" placeholder="One or two short sentences">${draft.body}</textarea>
      </label>
      <div class="field-row">
        ${segmented({ name: 'level', label: 'Level', options: LEVELS, value: draft.level })}
        ${segmented({ name: 'audience', label: 'Who sees it', options: AUDIENCES, value: draft.audience })}
      </div>
      ${switchField({ name: 'active', label: 'Showing now', hint: 'Switch off to hide it without deleting it', checked: draft.active })}`,
    read(form, draft, { strict }) {
      const value = {
        title: form.elements.title.value.trim(),
        body: form.elements.body.value.trim(),
        level: form.elements.level.value || 'info',
        audience: form.elements.audience.value || 'all',
        active: form.elements.active.checked,
      };
      if (draft.id) value.id = draft.id;
      if (strict && !value.title) throw new Error('Add a title.');
      return value;
    },
    preview: (value) => html`
      <div class="banner ${LEVEL_TONE[value.level] || 'info'}">
        <span class="banner-icon">${icon(LEVEL_ICON[value.level] || 'info', 18)}</span>
        <div class="banner-text">
          <strong>${value.title || 'Your title shows here'}</strong>
          ${value.body ? html`<p>${value.body}</p>` : ''}
        </div>
      </div>
      <p class="preview-note">${value.active ? AUDIENCE_HINT[value.audience] : 'Switched off, so nobody sees it yet.'}</p>`,
    save: (value) => api.saveAnnouncement(value),
    remove: (row) => api.deleteAnnouncement(row),
    removeText: (row) => `"${row.title}" stops showing in the app straight away. This cannot be undone.`,
  });
}
