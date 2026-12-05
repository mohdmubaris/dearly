import { api } from '../data.js';
import { html, paint, on, fmtNum, ago, initials, fmtDateTime } from '../util.js';
import { icon } from '../icons.js';
import { link, setGuard, clearGuard } from '../router.js';
import { pageHead, confirmDialog, toast, withBusy, switchField, errorState, avatar, badge } from '../ui.js';
import { FEATURES } from '../labels.js';

const VERSION = /^\d+\.\d+\.\d+$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const READ = {
  maintenance: (form) => ({ on: form.elements.on.checked, message: form.elements.message.value.trim() }),
  min_version: (form) => ({ value: form.elements.version.value.trim() }),
  support: (form) => ({ email: form.elements.email.value.trim(), hours: form.elements.hours.value.trim() }),
  features: (form, before) => ({ ...before, ...Object.fromEntries(FEATURES.map(([key]) => [key, form.elements[key].checked])) }),
};

const CHECK = {
  maintenance(value) {
    if (value.on && !value.message) throw new Error('Write the message people will see.');
  },
  min_version(value) {
    if (!VERSION.test(value.value)) throw new Error('Use three numbers with dots, like 1.2.0.');
  },
  support(value) {
    if (value.email && !EMAIL.test(value.email)) throw new Error('That email address does not look right.');
  },
  features() {},
};

const newer = (a, b) => {
  const left = String(a).split('.').map(Number);
  const right = String(b).split('.').map(Number);
  for (let i = 0; i < 3; i += 1) {
    if ((left[i] || 0) !== (right[i] || 0)) return (left[i] || 0) > (right[i] || 0);
  }
  return false;
};

const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

const foot = () => html`
  <p class="form-error" role="alert" hidden></p>
  <footer class="setting-foot">
    <span class="badge warn dirty-pill" hidden>Unsaved changes</span>
    <span class="spacer"></span>
    <button type="button" class="btn btn-ghost btn-sm" data-reset disabled>Reset</button>
    <button type="submit" class="btn btn-primary btn-sm" disabled>Save</button>
  </footer>`;

const head = (title, sub, extra = '') => html`
  <header class="card-head">
    <div class="card-head-text">
      <h2 class="card-title">${title}</h2>
      <p class="card-sub">${sub}</p>
    </div>
    ${extra}
  </header>`;

export function mount(host, ctx) {
  let alive = true;
  let stored = null;
  let admins = [];

  paint(host, html`
    ${pageHead({ title: 'Settings', sub: 'Switches for the whole app, and the people who can open this dashboard.' })}
    <div data-body></div>`);
  const body = host.querySelector('[data-body]');

  const formFor = (key) => body.querySelector(`form[data-key="${key}"]`);
  const isDirty = (key) => {
    const form = formFor(key);
    return Boolean(form && stored && !same(READ[key](form, stored[key]), stored[key]));
  };
  const anyDirty = () => Object.keys(READ).some(isDirty);

  function syncGuard() {
    if (!anyDirty()) {
      clearGuard();
      return;
    }
    setGuard({
      dirty: anyDirty,
      blocks: (next, current) => anyDirty() && next.path !== current.path,
      ask: () => confirmDialog({
        title: 'Leave without saving?',
        body: 'Some settings on this page have changes that are not saved.',
        confirmLabel: 'Leave',
        cancelLabel: 'Stay here',
        tone: 'danger',
      }),
    });
  }

  function syncForm(key) {
    const form = formFor(key);
    if (!form) return;
    const dirty = isDirty(key);
    form.querySelector('.dirty-pill').hidden = !dirty;
    form.querySelector('[data-reset]').disabled = !dirty;
    form.querySelector('[type="submit"]').disabled = !dirty;
    syncGuard();
  }

  const maintenanceState = () => (stored.maintenance.on ? badge('On now', 'warn') : badge('Off', 'mute'));

  function fill(key) {
    const form = formFor(key);
    const value = stored[key];
    if (key === 'maintenance') {
      form.elements.on.checked = Boolean(value.on);
      form.elements.message.value = value.message || '';
      paint(form.querySelector('[data-state]'), maintenanceState());
    } else if (key === 'min_version') {
      form.elements.version.value = value.value || '';
    } else if (key === 'support') {
      form.elements.email.value = value.email || '';
      form.elements.hours.value = value.hours || '';
    } else {
      FEATURES.forEach(([name]) => {
        form.elements[name].checked = value[name] !== false;
      });
    }
    form.querySelector('.form-error').hidden = true;
    syncForm(key);
  }

  function renderAdmins() {
    const slot = body.querySelector('[data-admins]');
    if (!slot) return;
    paint(slot, html`
      ${head(
        html`Admins <span class="count-pill">${fmtNum(admins.length)}</span>`,
        'People who can sign in to this dashboard.',
        html`<a class="btn btn-soft btn-sm" href="${link('/users', { role: 'admin' })}">Open in Users</a>`,
      )}
      ${admins.length ? html`
        <ul class="rows">
          ${admins.map((person) => {
            const self = api.me && person.id === api.me.id;
            return html`
              <li>
                <div class="row-link static">
                  ${avatar(initials(person.display_name, person.email))}
                  <span class="row-main">
                    <strong>${person.display_name || 'No name yet'}</strong>
                    <small>${person.email}</small>
                  </span>
                  <span class="row-side">
                    ${self ? badge('You', 'info') : ''}
                    ${person.status === 'suspended' ? badge('Suspended', 'bad') : ''}
                    <small title="${fmtDateTime(person.last_seen)}">Active ${ago(person.last_seen).toLowerCase()}</small>
                    ${self ? '' : html`<button type="button" class="btn btn-ghost btn-sm" data-demote="${person.id}">Remove admin</button>`}
                  </span>
                </div>
              </li>`;
          })}
        </ul>` : html`<p class="card-empty">No admins were found.</p>`}
      <p class="hint">To add an admin, open a person in Users and choose Make admin.</p>`);
  }

  function render() {
    paint(body, html`
      <div class="settings">
        <div class="settings-col">
          <form class="card glass-strong setting" data-key="maintenance" novalidate>
            ${head('Maintenance mode', 'Pause the app for everyone while you fix something.', html`<span data-state></span>`)}
            ${switchField({ name: 'on', label: 'Maintenance mode', hint: 'People see your message instead of the app', checked: stored.maintenance.on })}
            <label class="field">
              <span class="label">Message people see</span>
              <textarea class="textarea short" name="message" rows="3" maxlength="240" placeholder="We are making a few improvements and will be back shortly."></textarea>
            </label>
            ${foot()}
          </form>

          <form class="card glass-strong setting" data-key="support" novalidate>
            ${head('Support details', 'Shown in the app and on the support portal.')}
            <label class="field">
              <span class="label">Support email</span>
              <input class="input" name="email" type="email" autocomplete="off" spellcheck="false" maxlength="120">
            </label>
            <label class="field">
              <span class="label">Support hours</span>
              <input class="input" name="hours" maxlength="80" placeholder="Mon to Fri, 9am to 6pm">
            </label>
            ${foot()}
          </form>
        </div>

        <div class="settings-col">
          <form class="card glass-strong setting" data-key="min_version" novalidate>
            ${head('Minimum app version', 'People on an older version are asked to update.')}
            <label class="field">
              <span class="label">Oldest version that still works</span>
              <input class="input mono" name="version" inputmode="decimal" autocomplete="off" spellcheck="false" placeholder="1.0.0" maxlength="20">
              <small class="hint">Three numbers with dots, like 1.2.0.</small>
            </label>
            ${foot()}
          </form>

          <form class="card glass-strong setting" data-key="features" novalidate>
            ${head('Feature switches', 'Switch a part of the app off for everyone.')}
            <div class="switch-list">
              ${FEATURES.map(([key, label, hint]) => switchField({ name: key, label, hint, checked: stored.features[key] !== false }))}
            </div>
            ${foot()}
          </form>
        </div>

        <section class="card glass-strong setting wide" data-admins aria-label="Admins"></section>
      </div>`);
    Object.keys(READ).forEach(fill);
    renderAdmins();
  }

  async function load() {
    paint(body, html`
      <div class="settings" aria-busy="true">
        ${Array.from({ length: 2 }, () => html`
          <div class="card glass-strong setting" aria-hidden="true">
            <span class="skeleton" style="width:44%;height:16px"></span>
            <span class="skeleton" style="width:70%;height:12px;margin-top:10px"></span>
            <span class="skeleton block" style="height:46px;margin-top:22px"></span>
            <span class="skeleton block" style="height:46px;margin-top:14px"></span>
          </div>`)}
      </div>`);
    try {
      const [config, people] = await Promise.all([api.config(), api.admins()]);
      if (!alive) return;
      const features = config.features || {};
      stored = {
        maintenance: { on: Boolean(config.maintenance.on), message: config.maintenance.message || '' },
        min_version: { value: config.min_version.value || '' },
        support: { email: config.support.email || '', hours: config.support.hours || '' },
        features: { ...features, ...Object.fromEntries(FEATURES.map(([key]) => [key, features[key] !== false])) },
      };
      admins = people;
      render();
    } catch (error) {
      if (!alive) return;
      stored = null;
      paint(body, html`<section class="card glass-strong">${errorState(error.message || 'Something went wrong')}</section>`);
    }
  }

  async function confirmChange(key, value) {
    if (key === 'maintenance' && value.on && !stored.maintenance.on) {
      return confirmDialog({
        title: 'Turn on maintenance mode?',
        body: 'Everyone sees your message instead of the app until you turn this off again.',
        confirmLabel: 'Turn on',
        tone: 'danger',
      });
    }
    if (key === 'min_version' && newer(value.value, stored.min_version.value)) {
      return confirmDialog({
        title: `Require version ${value.value} or newer?`,
        body: 'People on an older version cannot use the app until they update.',
        confirmLabel: 'Require this version',
        tone: 'danger',
      });
    }
    const off = key === 'features' ? FEATURES.filter(([name]) => value[name] === false && stored.features[name] !== false) : [];
    if (off.length) {
      return confirmDialog({
        title: off.length === 1 ? `Switch off ${off[0][1]}?` : `Switch off ${fmtNum(off.length)} features?`,
        body: 'They disappear from the app for everyone until you switch them on again. Nothing people saved is deleted.',
        confirmLabel: 'Switch off',
        tone: 'danger',
      });
    }
    return true;
  }

  const savedText = (key, value, before) => {
    if (key === 'maintenance' && value.on !== before.on) return value.on ? 'Maintenance mode is on' : 'Maintenance mode is off';
    if (key === 'min_version') return `Minimum version is now ${value.value}`;
    return 'Saved';
  };

  async function save(form) {
    const key = form.dataset.key;
    const errorNode = form.querySelector('.form-error');
    errorNode.hidden = true;
    const value = READ[key](form, stored[key]);
    try {
      CHECK[key](value);
    } catch (error) {
      errorNode.textContent = error.message;
      errorNode.hidden = false;
      return;
    }
    if (!(await confirmChange(key, value)) || !alive) return;
    await withBusy(form.querySelector('[type="submit"]'), async () => {
      try {
        const before = stored[key];
        await api.saveConfig(key, value);
        if (!alive) return;
        stored[key] = value;
        toast(savedText(key, value, before));
        ctx.refresh();
      } catch (error) {
        errorNode.textContent = error.message || 'Something went wrong';
        errorNode.hidden = false;
      }
    });
    if (!alive) return;
    if (same(stored[key], value)) fill(key);
    else syncForm(key);
  }

  async function demote(id) {
    const person = admins.find((entry) => entry.id === id);
    if (!person) return;
    const who = person.display_name || person.email;
    const done = await confirmDialog({
      title: `Remove admin access from ${who}?`,
      body: 'They keep their Dearly account and lose access to this dashboard.',
      confirmLabel: 'Remove admin',
      tone: 'danger',
      action: () => api.setUserRole(id, 'user'),
    });
    if (!done || !alive) return;
    toast(`${who} is no longer an admin`);
    ctx.refresh();
    try {
      admins = await api.admins();
    } catch (error) {
      admins = admins.filter((entry) => entry.id !== id);
    }
    if (alive) renderAdmins();
  }

  on(body, 'submit', 'form[data-key]', (event, form) => {
    event.preventDefault();
    save(form);
  });
  on(body, 'input', 'form[data-key]', (event, form) => syncForm(form.dataset.key));
  on(body, 'change', 'form[data-key]', (event, form) => syncForm(form.dataset.key));
  on(body, 'click', '[data-reset]', (event, button) => fill(button.closest('form').dataset.key));
  on(body, 'click', '[data-demote]', (event, button) => demote(button.dataset.demote));
  on(body, 'click', '[data-retry]', () => load());

  load();

  return {
    update() {},
    destroy() {
      alive = false;
      clearGuard();
    },
  };
}
