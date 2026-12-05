import { initData, api } from './data.js';
import { html, paint, on, initials, fmtNum, debounce } from './util.js';
import { icon } from './icons.js';
import { start, subscribe, go, link } from './router.js';
import { installKeys, prepareToasts, withBusy, avatar } from './ui.js';
import * as overview from './views/overview.js';
import * as users from './views/users.js';
import * as couples from './views/couples.js';
import * as support from './views/support.js';
import * as help from './views/help.js';
import * as content from './views/content.js';
import * as announcements from './views/announcements.js';
import * as activity from './views/activity.js';
import * as settings from './views/settings.js';

const GROUPS = [
  {
    label: 'People',
    items: [
      { path: '/overview', label: 'Overview', glyph: 'grid', view: overview },
      { path: '/users', label: 'Users', glyph: 'users', view: users },
      { path: '/couples', label: 'Couples', glyph: 'heart', view: couples },
      { path: '/support', label: 'Support', glyph: 'support', view: support, count: true },
    ],
  },
  {
    label: 'In the app',
    items: [
      { path: '/help', label: 'Help articles', glyph: 'book', view: help },
      { path: '/content', label: 'Content', glyph: 'layers', view: content },
      { path: '/announcements', label: 'Announcements', glyph: 'megaphone', view: announcements },
    ],
  },
  {
    label: 'System',
    items: [
      { path: '/activity', label: 'Activity log', glyph: 'activity', view: activity },
      { path: '/settings', label: 'Settings', glyph: 'sliders', view: settings },
    ],
  },
];

const SECTIONS = GROUPS.flatMap((group) => group.items);

const ACCENTS = [
  ['rose', 'Rose', '#E8365D'],
  ['sunset', 'Sunset', '#F2622E'],
  ['orchid', 'Orchid', '#8B5CF6'],
  ['ocean', 'Ocean', '#2F7BF6'],
  ['mint', 'Mint', '#0FA37F'],
  ['berry', 'Berry', '#B4307C'],
];

const theme = window.DearlyTheme;
const app = document.getElementById('app');
let current = null;
let menuOpen = false;

function applyLook() {
  const query = new URLSearchParams(location.search);
  if (query.has('theme')) theme.setMode(query.get('theme'));
  if (query.has('accent')) theme.setAccent(query.get('accent'));
}

const themeButton = (cls) => html`<button type="button" class="${cls}" data-theme-toggle></button>`;

function syncLook() {
  const dark = theme.theme === 'dark';
  document.querySelectorAll('[data-theme-toggle]').forEach((button) => {
    button.setAttribute('aria-label', dark ? 'Switch to the light theme' : 'Switch to the dark theme');
    paint(button, html`${icon(dark ? 'sun' : 'moon', 16)}<span>${dark ? 'Light theme' : 'Dark theme'}</span>`);
  });
  document.querySelectorAll('[data-accent]').forEach((button) => {
    button.setAttribute('aria-pressed', String(button.dataset.accent === theme.accent));
  });
}

function bootScreen() {
  paint(app, html`
    <div class="boot" role="status" aria-label="Loading">
      <div class="loader" aria-hidden="true"><i></i><i></i></div>
    </div>`);
}

function failScreen(message) {
  paint(app, html`
    <main class="gate">
      <section class="gate-card glass-strong">
        <span class="gate-icon bad">${icon('alert', 22)}</span>
        <h1 class="gate-title display">This did not load</h1>
        <p class="gate-text">${message}</p>
        <button type="button" class="btn btn-primary" data-retry-boot>${icon('refresh', 16)}Try again</button>
      </section>
    </main>`);
  app.querySelector('[data-retry-boot]').addEventListener('click', () => boot());
}

function gateScreen() {
  document.title = 'Sign in · Dearly manage';
  paint(app, html`
    <main class="gate">
      <section class="gate-card glass-strong">
        <div class="gate-brand">
          <a class="brand" href="../"><span class="brand-mark"></span><span>Dearly</span></a>
          <span class="side-tag">Manage</span>
          <span class="spacer"></span>
          ${themeButton('btn btn-ghost btn-icon btn-sm gate-theme')}
        </div>
        ${api.demo ? html`
          <h1 class="gate-title display">Manage Dearly</h1>
          <p class="gate-text">This dashboard is not connected to a backend yet, so there is no account to sign in with. You can look around with made-up data instead.</p>
          <button type="button" class="btn btn-primary" data-enter>Explore with demo data</button>
          <p class="gate-note">${icon('shield', 15)}<span>Demo people are invented and nothing you change is saved.</span></p>` : html`
          <h1 class="gate-title display">Sign in to manage</h1>
          <p class="gate-text">For Dearly admins. Use the same email and password as in the app.</p>
          <form class="gate-form" novalidate>
            <label class="field">
              <span class="label">Email</span>
              <input class="input" type="email" name="email" autocomplete="username" autocapitalize="off" spellcheck="false" required data-autofocus>
            </label>
            <label class="field">
              <span class="label">Password</span>
              <input class="input" type="password" name="password" autocomplete="current-password" required>
            </label>
            <p class="form-error" role="alert" hidden></p>
            <button type="submit" class="btn btn-primary">Sign in</button>
          </form>
          <p class="gate-note">${icon('info', 15)}<span>Forgot your password? Reset it in the app, then sign in here.</span></p>`}
      </section>
    </main>`);
  syncLook();

  const enter = app.querySelector('[data-enter]');
  if (enter) {
    enter.addEventListener('click', () => {
      api.enter();
      shell();
    });
    enter.focus({ preventScroll: true });
  }

  const form = app.querySelector('.gate-form');
  if (!form) return;
  const errorNode = form.querySelector('.form-error');
  form.elements.email.focus({ preventScroll: true });
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    errorNode.hidden = true;
    const email = form.elements.email.value.trim();
    const password = form.elements.password.value;
    if (!email || !password) {
      errorNode.textContent = 'Enter your email and password.';
      errorNode.hidden = false;
      return;
    }
    await withBusy(form.querySelector('[type="submit"]'), async () => {
      try {
        await api.signIn(email, password);
        shell();
      } catch (error) {
        form.elements.password.value = '';
        errorNode.textContent = error.message || 'Sign-in did not work. Try again.';
        errorNode.hidden = false;
      }
    });
  });
}

function shell() {
  const me = api.me;
  paint(app, html`
    <div class="shell">
      <a class="skip-link" href="#view">Skip to content</a>
      <header class="topbar glass-strong">
        <button type="button" class="btn btn-ghost btn-icon btn-sm" data-menu aria-label="Open the menu" aria-expanded="false" aria-controls="sidebar">${icon('menu', 18)}</button>
        <a class="brand" href="${link('/overview')}" aria-label="Dearly manage, overview"><span class="brand-mark"></span></a>
        <strong class="topbar-title" data-title></strong>
        ${api.demo ? html`<span class="badge mute demo-badge">Demo data</span>` : ''}
      </header>
      <div class="scrim" data-scrim hidden></div>
      <aside class="sidebar glass-strong" id="sidebar" aria-label="Dearly manage">
        <div class="side-top">
          <a class="brand" href="${link('/overview')}"><span class="brand-mark"></span><span>Dearly</span></a>
          <span class="side-tag">Manage</span>
          <button type="button" class="btn btn-ghost btn-icon btn-sm side-close" data-menu-close aria-label="Close the menu">${icon('x', 16)}</button>
        </div>
        ${api.demo ? html`<p class="demo-flag" title="Everything here is generated and resets when you reload">${icon('info', 14)}<span>Demo data</span></p>` : ''}
        <nav class="side-nav" aria-label="Sections">
          ${GROUPS.map((group) => html`
            <p class="side-cap">${group.label}</p>
            <ul>
              ${group.items.map((item) => html`
                <li>
                  <a class="side-link" href="${link(item.path)}" data-path="${item.path}">
                    ${icon(item.glyph, 18)}
                    <span>${item.label}</span>
                    ${item.count ? html`<span class="side-count" data-support-count hidden></span>` : ''}
                  </a>
                </li>`)}
            </ul>`)}
        </nav>
        <div class="side-foot">
          <div class="side-look">
            ${themeButton('side-theme')}
            <div class="accents" role="group" aria-label="Accent colour">
              ${ACCENTS.map(([key, name, colour]) => html`<button type="button" class="accent-dot" data-accent="${key}" style="--dot:${colour}" aria-pressed="false" aria-label="${name} accent" title="${name}"></button>`)}
            </div>
          </div>
          <div class="side-me">
            ${avatar(initials(me.name, me.email))}
            <span class="row-main">
              <strong>${me.name || 'Admin'}</strong>
              <small title="${me.email}">${me.email}</small>
            </span>
            <button type="button" class="btn btn-ghost btn-icon btn-sm" data-sign-out aria-label="Sign out" title="Sign out">${icon('log-out', 16)}</button>
          </div>
        </div>
      </aside>
      <main class="content" id="view" tabindex="-1"></main>
    </div>`);

  const root = app.querySelector('.shell');
  const view = app.querySelector('#view');
  const sidebar = app.querySelector('.sidebar');
  const topbar = app.querySelector('.topbar');
  const scrim = app.querySelector('[data-scrim]');
  const menuButton = app.querySelector('[data-menu]');
  const title = app.querySelector('[data-title]');
  const countNode = app.querySelector('[data-support-count]');
  const narrow = window.matchMedia('(max-width: 900px)');

  function setMenu(open, { focus = true } = {}) {
    if (menuOpen === open) return;
    menuOpen = open;
    root.classList.toggle('menu-open', open);
    scrim.hidden = !open;
    menuButton.setAttribute('aria-expanded', String(open));
    view.inert = open;
    topbar.inert = open;
    if (!focus) return;
    if (open) {
      const target = sidebar.querySelector('.side-link[aria-current="page"]') || sidebar.querySelector('.side-link');
      if (target) target.focus({ preventScroll: true });
    } else {
      menuButton.focus({ preventScroll: true });
    }
  }

  const ctx = {
    setSupportCount(count) {
      const value = Number(count) || 0;
      countNode.hidden = value === 0;
      countNode.textContent = fmtNum(value);
      countNode.setAttribute('aria-label', `${fmtNum(value)} open`);
    },
    refresh: debounce(async () => {
      try {
        const result = await api.tickets({ limit: 1 });
        ctx.setSupportCount(result.counts.open);
      } catch (error) {
        return;
      }
    }, 400),
  };

  function show(next) {
    const section = SECTIONS.find((entry) => entry.path === next.path);
    if (!section) {
      go('/overview', {}, { replace: true });
      return;
    }
    if (current && current.path === next.path) {
      current.instance.update(next.params);
      return;
    }
    if (current) current.instance.destroy();
    setMenu(false, { focus: false });
    const host = document.createElement('div');
    host.className = 'view';
    view.replaceChildren(host);
    window.scrollTo(0, 0);
    document.title = `${section.label} · Dearly manage`;
    title.textContent = section.label;
    sidebar.querySelectorAll('.side-link').forEach((node) => {
      if (node.dataset.path === section.path) node.setAttribute('aria-current', 'page');
      else node.removeAttribute('aria-current');
    });
    current = { path: section.path, instance: section.view.mount(host, ctx) };
  }

  async function signOut(button) {
    await withBusy(button, async () => {
      if (current) current.instance.destroy();
      current = null;
      try {
        await api.signOut();
      } finally {
        history.replaceState(null, '', location.pathname);
        location.reload();
      }
    });
  }

  on(root, 'click', '.skip-link', (event) => {
    event.preventDefault();
    view.focus();
  });
  menuButton.addEventListener('click', () => setMenu(true));
  scrim.addEventListener('click', () => setMenu(false));
  on(root, 'click', '[data-menu-close]', () => setMenu(false));
  on(root, 'click', '[data-theme-toggle]', () => theme.toggle());
  on(root, 'click', '[data-accent]', (event, button) => theme.setAccent(button.dataset.accent));
  on(root, 'click', '[data-sign-out]', (event, button) => signOut(button));
  on(sidebar, 'click', '.side-link', () => setMenu(false, { focus: false }));
  narrow.addEventListener('change', () => {
    if (!narrow.matches) setMenu(false, { focus: false });
  });

  installKeys({
    onEscape() {
      if (menuOpen) setMenu(false);
    },
    onSlash() {
      const input = view.querySelector('input[type="search"]');
      if (!input) return false;
      input.focus();
      input.select();
      return true;
    },
  });

  prepareToasts();
  syncLook();
  subscribe(show);
  show(start());
  ctx.refresh();
  if (!api.demo) setInterval(() => ctx.refresh(), 60000);
}

async function boot() {
  bootScreen();
  try {
    await initData();
  } catch (error) {
    failScreen(error.message || 'The dashboard could not start. Check your connection and try again.');
    return;
  }
  let me = null;
  try {
    me = await api.session();
  } catch (error) {
    me = null;
  }
  if (me) shell();
  else gateScreen();
}

applyLook();
document.addEventListener('dearly:theme', syncLook);
boot();
