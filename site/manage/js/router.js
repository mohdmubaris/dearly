const HOME = '/overview';
const subscribers = new Set();
let guard = null;
let current = read();

function read() {
  const text = location.hash.replace(/^#/, '');
  const cut = text.indexOf('?');
  const path = (cut === -1 ? text : text.slice(0, cut)) || HOME;
  const params = new URLSearchParams(cut === -1 ? '' : text.slice(cut + 1));
  const query = params.toString();
  return { path, params, hash: `#${path}${query ? `?${query}` : ''}` };
}

function build(path, entries) {
  const params = new URLSearchParams();
  entries.forEach(([key, value]) => {
    if (value !== null && value !== undefined && value !== '') params.set(key, String(value));
  });
  const query = params.toString();
  return `#${path}${query ? `?${query}` : ''}`;
}

export const route = () => current;

export const link = (path, params = {}) => build(path, Object.entries(params));

export function linkWith(changes) {
  const merged = new Map(current.params.entries());
  Object.entries(changes).forEach(([key, value]) => merged.set(key, value));
  return build(current.path, [...merged.entries()]);
}

function move(hash, replace) {
  if (hash === current.hash) return;
  if (replace) {
    location.replace(`${location.pathname}${location.search}${hash}`);
  } else {
    location.hash = hash;
  }
}

export function go(path, params = {}, { replace = false } = {}) {
  move(link(path, params), replace);
}

export function patch(changes, { replace = false } = {}) {
  move(linkWith(changes), replace);
}

export function subscribe(fn) {
  subscribers.add(fn);
  return () => subscribers.delete(fn);
}

export function setGuard(next) {
  guard = next;
}

export function clearGuard() {
  guard = null;
}

async function onChange() {
  const next = read();
  if (next.hash === current.hash) return;
  if (guard && guard.blocks(next, current)) {
    const held = guard;
    history.replaceState(null, '', current.hash);
    const leave = await held.ask();
    if (!leave) return;
    if (guard === held) guard = null;
    location.hash = next.hash;
    return;
  }
  const previous = current;
  current = next;
  subscribers.forEach((fn) => fn(current, previous));
}

export function start() {
  current = read();
  window.addEventListener('hashchange', onChange);
  window.addEventListener('beforeunload', (event) => {
    if (guard && guard.dirty && guard.dirty()) {
      event.preventDefault();
      event.returnValue = '';
    }
  });
  return current;
}
