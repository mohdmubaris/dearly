import { html, raw, paint, on, ago, copyText, debounce, readStore, writeStore, plural } from '../../../manage/js/util.js';
import { toast, emptyState } from '../../../manage/js/ui.js';
import { icon } from '../icons.js';
import { TOPIC_ICON, rank, mark, excerpt, terms } from '../articles.js';
import { LEVEL_ICON, LEVEL_TONE } from '../labels.js';
import { href, quietly } from '../router.js';
import { domId, scrollMode, coarsePointer } from '../util.js';

const HIDDEN_KEY = 'dearly-support-hidden-news';

const readHidden = () => {
  const list = readStore(HIDDEN_KEY, []);
  return Array.isArray(list) ? list.map(String) : [];
};

const writeHidden = (list) => writeStore(HIDDEN_KEY, [...new Set(list)].slice(-50));

const skeleton = () => html`
  <div class="qa-list" aria-hidden="true">
    ${[58, 44, 66, 50, 38].map((width) => html`<div class="qa glass sk"><span class="skeleton" style="width:${width}%"></span></div>`)}
  </div>`;

function topicsOf(articles) {
  const seen = [];
  articles.forEach((article) => {
    if (!seen.includes(article.category)) seen.push(article.category);
  });
  return seen;
}

function groupsOf(articles) {
  const map = new Map();
  articles.forEach((article) => {
    if (!map.has(article.category)) map.set(article.category, []);
    map.get(article.category).push(article);
  });
  return [...map.entries()];
}

export function mountHelp(root, ctx, route) {
  let alive = true;
  let ready = false;
  let articles = [];
  let query = '';
  let topic = '';
  let pending = route.article || '';
  const open = new Set();

  paint(root, html`
    <section class="hero">
      <div class="drift" aria-hidden="true">${Array.from({ length: 7 }, () => raw('<i class="heart"></i>'))}</div>
      <div class="narrow">
        <p class="eyebrow"><i class="heart" aria-hidden="true"></i>Help centre</p>
        <h1 class="hero-title display" tabindex="-1" data-title>How can we <em class="grad-text">help</em>?</h1>
        <p class="hero-lead">Search our answers, or send us a message.</p>
        <form class="search glass-strong" role="search" data-search>
          ${icon('search', 20)}
          <label class="sr-only" for="help-q">Search the help centre</label>
          <input id="help-q" type="search" name="q" placeholder="Search for an answer" autocomplete="off" autocapitalize="off" spellcheck="false" enterkeyhint="search" maxlength="80">
          <kbd class="search-key" aria-hidden="true">/</kbd>
          <button type="button" class="search-clear" data-clear aria-label="Clear search" hidden>${icon('x', 16)}</button>
        </form>
        <div class="topics" role="group" aria-label="Topics" data-topics></div>
      </div>
    </section>
    <section class="news narrow" aria-labelledby="news-title" data-news hidden></section>
    <section class="answers narrow" aria-labelledby="answers-title" data-answers>
      <div class="answers-head">
        <h2 class="answers-title" id="answers-title" tabindex="-1">Common questions</h2>
        <p class="answers-count" aria-live="polite" data-total></p>
      </div>
      <div data-list aria-busy="true">${skeleton()}</div>
    </section>
    <section class="more narrow" aria-labelledby="more-title">
      <div class="more-card glass-strong">
        <span class="more-icon">${icon('message', 24)}</span>
        <div class="more-text">
          <h2 id="more-title">Still need help?</h2>
          <p>Send us a message and we will reply right here.</p>
        </div>
        <div class="more-actions">
          <a class="btn btn-primary" href="${href.contact()}">${icon('send', 16)}Contact us</a>
          <a class="text-link" href="${href.requests()}">My requests</a>
        </div>
      </div>
    </section>`);

  const form = root.querySelector('[data-search]');
  const input = root.querySelector('#help-q');
  const clearButton = root.querySelector('[data-clear]');
  const topicsNode = root.querySelector('[data-topics]');
  const newsNode = root.querySelector('[data-news]');
  const answersNode = root.querySelector('[data-answers]');
  const countNode = root.querySelector('[data-total]');
  const listNode = root.querySelector('[data-list]');

  function item(article, level, words) {
    const key = domId(article.id);
    const isOpen = open.has(article.id);
    const searching = words.length > 0;
    return html`
      <div class="qa glass${isOpen ? ' open' : ''}" data-qa="${article.id}">
        ${raw(`<${level} class="qa-h">`)}
          <button type="button" class="qa-btn" id="qa-btn-${key}" aria-expanded="${String(isOpen)}" aria-controls="qa-panel-${key}">
            <span class="qa-q">
              <span class="qa-title">${searching ? mark(article.title, words) : article.title}</span>
              ${searching ? html`<span class="qa-hint">${mark(excerpt(article.body, words), words)}</span>` : ''}
            </span>
            <span class="qa-ic" aria-hidden="true"></span>
          </button>
        ${raw(`</${level}>`)}
        <div class="qa-panel" id="qa-panel-${key}">
          <div class="qa-inner">
            <p class="qa-a">${searching ? mark(article.body, words) : article.body}</p>
            <div class="qa-foot">
              ${searching ? html`<span class="tag">${article.category}</span>` : ''}
              <button type="button" class="link-btn" data-copy="${article.id}">${icon('link', 14)}Copy link</button>
            </div>
          </div>
        </div>
      </div>`;
  }

  function syncTopics() {
    topicsNode.querySelectorAll('[data-topic]').forEach((button) => {
      button.setAttribute('aria-pressed', String(button.dataset.topic === topic));
    });
  }

  function renderTopics() {
    const names = topicsOf(articles);
    paint(topicsNode, names.length ? html`
      <button type="button" class="topic" data-topic="" aria-pressed="${String(!topic)}">All topics</button>
      ${names.map((name) => html`<button type="button" class="topic" data-topic="${name}" aria-pressed="${String(topic === name)}">${name}</button>`)}` : '');
  }

  function renderList() {
    if (!ready) return;
    listNode.removeAttribute('aria-busy');
    const words = terms(query);
    if (!articles.length) {
      countNode.textContent = '';
      paint(listNode, html`<div class="glass-strong card">${emptyState({
        glyph: 'book',
        title: 'No answers yet',
        text: 'Send us a message and we will help.',
        action: html`<a class="btn btn-primary btn-sm" href="${href.contact()}">Contact us</a>`,
      })}</div>`);
      return;
    }
    if (words.length) {
      const found = rank(articles, query).map((entry) => entry.article);
      const shown = query.trim();
      countNode.textContent = found.length ? `${plural(found.length, 'answer', 'answers')} for “${shown}”` : `No answers for “${shown}”`;
      paint(listNode, found.length
        ? html`<div class="qa-list">${found.map((article) => item(article, 'h3', words))}</div>`
        : html`<div class="glass-strong card">${emptyState({
          glyph: 'search',
          title: 'No answers found',
          text: 'Try a different word, or send us a message.',
          action: html`
            <div class="empty-actions">
              <button type="button" class="btn btn-ghost btn-sm" data-reset>Clear search</button>
              <a class="btn btn-primary btn-sm" href="${href.contact()}">Contact us</a>
            </div>`,
        })}</div>`);
      return;
    }
    const shown = topic ? articles.filter((article) => article.category === topic) : articles;
    countNode.textContent = topic ? `${plural(shown.length, 'answer', 'answers')} in ${topic}` : plural(shown.length, 'answer', 'answers');
    paint(listNode, groupsOf(shown).map(([name, list]) => html`
      <div class="group">
        <h3 class="group-head"><span class="group-icon">${icon(TOPIC_ICON[name] || 'book', 16)}</span>${name}</h3>
        <div class="qa-list">${list.map((article) => item(article, 'h4', []))}</div>
      </div>`));
  }

  const typed = debounce(renderList, 140);

  function setOpen(node, id, value) {
    if (value) open.add(id);
    else open.delete(id);
    node.classList.toggle('open', value);
    node.querySelector('.qa-btn').setAttribute('aria-expanded', String(value));
  }

  function clearSearch() {
    typed.cancel();
    input.value = '';
    query = '';
    clearButton.hidden = true;
    renderList();
  }

  function reveal(id) {
    const article = articles.find((entry) => entry.id === id);
    if (!article) {
      quietly(href.help());
      toast('We could not find that answer.', 'info');
      return;
    }
    typed.cancel();
    if (query || topic) {
      query = '';
      topic = '';
      input.value = '';
      clearButton.hidden = true;
      syncTopics();
    }
    open.add(id);
    renderList();
    const node = [...listNode.querySelectorAll('[data-qa]')].find((entry) => entry.dataset.qa === id);
    if (!node) return;
    node.scrollIntoView({ behavior: scrollMode(), block: 'start' });
    node.querySelector('.qa-btn').focus({ preventScroll: true });
    node.classList.remove('flash');
    void node.offsetWidth;
    node.classList.add('flash');
  }

  input.addEventListener('input', () => {
    query = input.value;
    clearButton.hidden = !query;
    if (query.trim() && topic) {
      topic = '';
      syncTopics();
    }
    typed();
  });

  input.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && input.value) {
      event.stopPropagation();
      clearSearch();
    }
  });

  clearButton.addEventListener('click', () => {
    clearSearch();
    input.focus();
  });

  form.addEventListener('submit', (event) => {
    event.preventDefault();
    typed.cancel();
    renderList();
    if (coarsePointer()) input.blur();
    if (terms(query).length && answersNode.getBoundingClientRect().top > window.innerHeight * 0.6) {
      answersNode.scrollIntoView({ behavior: scrollMode(), block: 'start' });
    }
  });

  on(topicsNode, 'click', '[data-topic]', (event, button) => {
    topic = button.dataset.topic;
    if (query) {
      typed.cancel();
      input.value = '';
      query = '';
      clearButton.hidden = true;
    }
    syncTopics();
    renderList();
    button.scrollIntoView({ behavior: scrollMode(), block: 'nearest', inline: 'nearest' });
  });

  on(listNode, 'click', '.qa-btn', (event, button) => {
    const node = button.closest('[data-qa]');
    const id = node.dataset.qa;
    const next = !open.has(id);
    setOpen(node, id, next);
    if (next) quietly(href.article(id));
    else if (location.hash === href.article(id)) quietly(href.help());
  });

  on(listNode, 'click', '[data-copy]', async (event, button) => {
    const id = button.dataset.copy;
    quietly(href.article(id));
    const done = await copyText(`${location.origin}${location.pathname}${href.article(id)}`);
    toast(done ? 'Link copied' : 'Could not copy. The link is in your address bar.', done ? 'ok' : 'info');
  });

  on(listNode, 'click', '[data-reset]', () => {
    clearSearch();
    input.focus();
  });

  on(newsNode, 'click', '[data-hide]', (event, button) => {
    const row = button.closest('li');
    const buttons = [...newsNode.querySelectorAll('[data-hide]')];
    const index = buttons.indexOf(button);
    writeHidden([...readHidden(), button.dataset.hide]);
    row.remove();
    const rest = [...newsNode.querySelectorAll('[data-hide]')];
    if (!newsNode.querySelector('li')) newsNode.hidden = true;
    const next = rest[Math.min(index, rest.length - 1)];
    if (next) next.focus();
    else root.querySelector('#answers-title').focus({ preventScroll: true });
  });

  async function loadArticles(newsDone) {
    const list = await ctx.articles();
    if (!alive) return;
    articles = Array.isArray(list) ? list : [];
    ready = true;
    renderTopics();
    renderList();
    if (!pending) return;
    await newsDone;
    if (!alive || !pending) return;
    const id = pending;
    pending = '';
    reveal(id);
  }

  async function loadNews() {
    const notices = await ctx.notices();
    if (!alive || !notices) return;
    const hidden = new Set(readHidden());
    const items = [];
    if (notices.maintenance && notices.maintenance.on) {
      items.push({
        id: 'maintenance',
        level: 'warning',
        title: 'Dearly is being updated',
        body: notices.maintenance.message || 'Some things may not work for a short while.',
        fixed: true,
      });
    }
    (notices.announcements || []).forEach((entry) => {
      if (!hidden.has(String(entry.id))) items.push(entry);
    });
    if (!items.length) return;
    newsNode.hidden = false;
    paint(newsNode, html`
      <h2 class="sec-label" id="news-title">${icon('megaphone', 15)}Updates</h2>
      <ul class="news-list">
        ${items.map((entry, index) => html`
          <li class="news-item glass-strong ${LEVEL_TONE[entry.level] || 'info'}" style="--i:${index}">
            <span class="news-icon">${icon(LEVEL_ICON[entry.level] || 'info', 18)}</span>
            <div class="news-text">
              <h3>${entry.title}</h3>
              ${entry.body ? html`<p>${entry.body}</p>` : ''}
              ${entry.created_at ? html`<small>${ago(entry.created_at)}</small>` : ''}
            </div>
            ${entry.fixed ? '' : html`<button type="button" class="icon-btn news-x" data-hide="${entry.id}" aria-label="Hide update: ${entry.title}">${icon('x', 15)}</button>`}
          </li>`)}
      </ul>`);
  }

  loadArticles(loadNews().catch(() => null));

  return {
    update(next) {
      if (next.article) {
        if (ready) {
          pending = '';
          reveal(next.article);
        } else {
          pending = next.article;
        }
        return;
      }
      window.scrollTo({ top: 0, behavior: scrollMode() });
    },
    focusSearch() {
      const box = form.getBoundingClientRect();
      if (box.top < 0 || box.bottom > window.innerHeight) form.scrollIntoView({ behavior: scrollMode(), block: 'center' });
      input.focus({ preventScroll: true });
      input.select();
      return true;
    },
    destroy() {
      alive = false;
      typed.cancel();
    },
  };
}
