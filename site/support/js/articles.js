import { html, esc, raw } from '../../manage/js/util.js';

export const TOPIC_ICON = {
  'Getting started': 'heart',
  Privacy: 'lock',
  Reminders: 'bell',
  Widgets: 'grid',
  'Long distance': 'globe',
  Games: 'dice',
  Account: 'user',
};

const STOP = new Set([
  'a', 'an', 'and', 'are', 'at', 'be', 'but', 'by', 'can', 'did', 'do', 'does', 'for', 'from', 'get', 'has', 'have',
  'how', 'i', 'if', 'im', 'in', 'is', 'it', 'its', 'me', 'my', 'no', 'not', 'of', 'on', 'or', 'our', 'so', 'that',
  'the', 'there', 'this', 'to', 'us', 'was', 'we', 'what', 'when', 'where', 'which', 'who', 'why', 'will', 'with',
  'you', 'your',
]);

export function sortArticles(rows) {
  return (Array.isArray(rows) ? rows : [])
    .filter((row) => row && row.id && row.title && row.published !== false)
    .map((row) => ({
      id: String(row.id),
      title: String(row.title),
      body: String(row.body || ''),
      category: String(row.category || 'General'),
      sort_order: Number(row.sort_order) || 0,
    }))
    .sort((a, b) => a.sort_order - b.sort_order || a.id.localeCompare(b.id));
}

export function terms(query) {
  const words = String(query || '')
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .split(/[^a-z0-9]+/)
    .filter((word) => word.length > 1 || /\d/.test(word));
  const useful = words.filter((word) => !STOP.has(word));
  const list = (useful.length ? useful : words).map((word) => (word.length > 3 && word.endsWith('s') && !word.endsWith('ss') ? word.slice(0, -1) : word));
  return [...new Set(list)].slice(0, 8);
}

export function rank(articles, query) {
  const words = terms(query);
  if (!words.length) return [];
  return articles
    .map((article) => {
      const title = article.title.toLowerCase();
      const topic = article.category.toLowerCase();
      const body = article.body.toLowerCase();
      let hits = 0;
      let score = 0;
      words.forEach((word) => {
        const inTitle = title.includes(word);
        const inTopic = topic.includes(word);
        const inBody = body.includes(word);
        if (inTitle) score += 4;
        if (inTopic) score += 2;
        if (inBody) score += 1;
        if (inTitle || inTopic || inBody) hits += 1;
      });
      return { article, hits, score: hits * 10 + score };
    })
    .filter((entry) => entry.hits > 0)
    .sort((a, b) => b.score - a.score || a.article.sort_order - b.article.sort_order);
}

export function mark(text, words) {
  const value = String(text ?? '');
  const list = words
    .filter(Boolean)
    .slice()
    .sort((a, b) => b.length - a.length)
    .map((word) => word.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
  if (!list.length) return html`${value}`;
  const parts = value.split(new RegExp(`([\\p{L}\\p{N}]*(?:${list.join('|')})[\\p{L}\\p{N}]*)`, 'giu'));
  return raw(parts.map((part, index) => (index % 2 ? `<mark>${esc(part)}</mark>` : esc(part))).join(''));
}

export function excerpt(text, words, size = 120) {
  const value = String(text ?? '');
  if (value.length <= size) return value;
  const lower = value.toLowerCase();
  let at = -1;
  words.forEach((word) => {
    const found = lower.indexOf(word);
    if (found >= 0 && (at < 0 || found < at)) at = found;
  });
  if (at < 0) return `${value.slice(0, size).trimEnd()}…`;
  let start = Math.max(0, at - 40);
  if (start > 0) {
    const space = value.indexOf(' ', start);
    if (space >= 0 && space < at) start = space + 1;
  }
  const end = Math.min(value.length, start + size);
  return `${start > 0 ? '…' : ''}${value.slice(start, end).trim()}${end < value.length ? '…' : ''}`;
}
