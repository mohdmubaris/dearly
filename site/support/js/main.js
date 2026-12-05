import { html, paint, plural, debounce } from '../../manage/js/util.js';
import { prepareToasts, toast, installKeys } from '../../manage/js/ui.js';
import { icon } from './icons.js';
import { createData } from './data.js';
import { startRouter, onRoute, readRoute, go } from './router.js';
import { readSeen, isNew, emptyNotices } from './util.js';
import { mountHelp } from './views/help.js';
import { mountContact } from './views/contact.js';
import { mountRequests } from './views/requests.js';
import { mountThread } from './views/thread.js';

const VIEWS = { help: mountHelp, contact: mountContact, requests: mountRequests, thread: mountThread };
const TITLES = { help: 'Help centre', contact: 'Contact us', requests: 'My requests', thread: 'Your request' };
const NAV_OF = { help: 'help', requests: 'requests', thread: 'requests' };

const root = document.documentElement;
const main = document.getElementById('main');
const themeApi = window.DearlyTheme;

let current = null;
let articlesCache = null;
let noticesCache = null;
let countNo = 0;
let unwatchCount = null;

const ctx = {
  data: null,
  user: null,
  demo: false,
  drafts: new Map(),
  articles() {
    if (!articlesCache) {
      articlesCache = ctx.data.articles().catch(() => {
        articlesCache = null;
        return [];
      });
    }
    return articlesCache;
  },
  notices() {
    if (!noticesCache) {
      noticesCache = ctx.data.notices().catch(() => {
        noticesCache = null;
        return emptyNotices();
      });
    }
    return noticesCache;
  },
  setUser(user) {
    applyUser(user);
  },
  async signOut() {
    await ctx.data.signOut().catch(() => null);
    applyUser(null);
    toast('You are signed out', 'info');
  },
  refreshCount() {
    refreshCount();
  },
};

function blend(hex, base, share) {
  const parse = (value) => [1, 3, 5].map((at) => parseInt(value.slice(at, at + 2), 16));
  const a = parse(hex);
  const b = parse(base);
  return `#${a.map((part, i) => Math.round(part * share + b[i] * (1 - share)).toString(16).padStart(2, '0')).join('')}`;
}

function applyLook() {
  if (!themeApi) return;
  const params = new URLSearchParams(location.search);
  const theme = params.get('theme');
  const accent = params.get('accent');
  if (theme && ['light', 'dark', 'system'].includes(theme)) themeApi.setMode(theme);
  if (accent && themeApi.accents.includes(accent)) themeApi.setAccent(accent);
}

function syncTheme() {
  const dark = root.dataset.theme === 'dark';
  const toggle = document.querySelector('[data-theme-toggle]');
  if (toggle) toggle.setAttribute('aria-label', dark ? 'Switch to light mode' : 'Switch to dark mode');
  const meta = document.querySelector('meta[name="theme-color"]');
  const primary = getComputedStyle(root).getPropertyValue('--p').trim();
  if (meta && /^#[0-9a-f]{6}$/i.test(primary)) meta.setAttribute('content', dark ? blend(primary, '#0F0C10', 0.07) : blend(primary, '#FFFFFF', 0.05));
}

function setCount(count) {
  const bubble = document.querySelector('[data-count]');
  const label = document.querySelector('[data-count-label]');
  if (bubble) {
    bubble.hidden = !count;
    bubble.textContent = count > 9 ? '9+' : String(count);
  }
  if (label) label.textContent = count ? `, ${plural(count, 'new reply', 'new replies')}` : '';
}

async function refreshCount() {
  countNo += 1;
  const mine = countNo;
  if (!ctx.user || !ctx.data || ctx.data.mode === 'offline') {
    setCount(0);
    return;
  }
  try {
    const tickets = await ctx.data.tickets();
    if (mine !== countNo) return;
    const seen = readSeen();
    setCount((tickets || []).filter((ticket) => isNew(ticket, seen)).length);
  } catch (error) {
    if (mine === countNo) setCount(0);
  }
}

function watchCount() {
  if (unwatchCount) unwatchCount();
  unwatchCount = ctx.user ? ctx.data.watch({}, debounce(refreshCount, 800)) : null;
}

function markNav(view) {
  const active = NAV_OF[view] || '';
  document.querySelectorAll('[data-nav]').forEach((link) => {
    if (link.dataset.nav === active) link.setAttribute('aria-current', 'page');
    else link.removeAttribute('aria-current');
  });
}

const keyOf = (route) => (route.view === 'thread' ? `thread:${route.id}` : route.view);

function failure(node) {
  paint(node, html`
    <div class="page narrow">
      <div class="glass-strong card">
        <div class="empty">
          <span class="empty-icon bad">${icon('alert', 24)}</span>
          <h1 class="empty-title" tabindex="-1" data-title>This page did not load</h1>
          <p class="empty-text">Check your connection, then reload the page.</p>
          <button type="button" class="btn btn-soft btn-sm" data-reload>${icon('refresh', 15)}Reload</button>
        </div>
      </div>
    </div>`);
  const button = node.querySelector('[data-reload]');
  if (button) button.addEventListener('click', () => location.reload());
}

function show(route, first = false) {
  markNav(route.view);
  const key = keyOf(route);
  if (current && current.key === key) {
    if (current.view.update) current.view.update(route);
    return;
  }
  if (current && current.view.destroy) current.view.destroy();
  const node = document.createElement('div');
  node.className = 'view';
  main.replaceChildren(node);
  const mount = VIEWS[route.view] || mountHelp;
  let view = {};
  try {
    view = mount(node, ctx, route) || {};
  } catch (error) {
    failure(node);
  }
  current = { key, view };
  document.title = `${TITLES[route.view] || TITLES.help} · Dearly`;
  if (first) return;
  window.scrollTo({ top: 0, behavior: 'auto' });
  if (route.view === 'help' && route.article) return;
  const title = node.querySelector('[data-title]');
  if (title) title.focus({ preventScroll: true });
}

function applyUser(user) {
  const before = ctx.user ? ctx.user.id : '';
  const after = user ? user.id : '';
  ctx.user = user || null;
  if (before === after) return;
  noticesCache = null;
  if (current && current.view.destroy) current.view.destroy();
  current = null;
  show(readRoute());
  watchCount();
  refreshCount();
}

function wireChrome() {
  const toggle = document.querySelector('[data-theme-toggle]');
  if (toggle && themeApi) toggle.addEventListener('click', () => themeApi.toggle());
  document.addEventListener('dearly:theme', syncTheme);
  const skip = document.querySelector('[data-skip]');
  if (skip) {
    skip.addEventListener('click', (event) => {
      event.preventDefault();
      const target = main.querySelector('[data-title]') || main;
      target.focus();
    });
  }
  document.addEventListener('click', (event) => {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    const link = event.target instanceof Element ? event.target.closest('a[href^="#"]') : null;
    if (!link || link.hasAttribute('data-skip')) return;
    const target = link.getAttribute('href');
    if (target === location.hash || (target === '#/' && !location.hash)) {
      event.preventDefault();
      go(target);
    }
  });
  const year = document.querySelector('[data-year]');
  if (year) year.textContent = String(new Date().getFullYear());
}

async function boot() {
  applyLook();
  syncTheme();
  wireChrome();
  prepareToasts();
  try {
    ctx.data = await createData();
  } catch (error) {
    failure(main);
    return;
  }
  ctx.demo = ctx.data.mode === 'demo';
  const pill = document.querySelector('[data-demo]');
  if (pill) pill.hidden = !ctx.demo;
  try {
    ctx.user = await ctx.data.session();
  } catch (error) {
    ctx.user = null;
  }
  ctx.data.onAuth((user) => applyUser(user));
  installKeys({
    onSlash: () => Boolean(current && current.view.focusSearch && current.view.focusSearch()),
  });
  onRoute((route) => show(route));
  show(startRouter(), true);
  watchCount();
  refreshCount();
}

boot();
