const listeners = new Set();

function decode(value) {
  try {
    return decodeURIComponent(value);
  } catch (error) {
    return value;
  }
}

export function readRoute() {
  const text = location.hash.replace(/^#/, '');
  if (text.startsWith('a=')) return { view: 'help', article: decode(text.slice(2)) };
  const cut = text.indexOf('?');
  const path = (cut === -1 ? text : text.slice(0, cut)).replace(/^\/+|\/+$/g, '');
  const params = new URLSearchParams(cut === -1 ? '' : text.slice(cut + 1));
  const [head, tail] = path.split('/');
  if (head === 'contact') return { view: 'contact' };
  if (head === 'requests' && tail) return { view: 'thread', id: decode(tail) };
  if (head === 'requests') return { view: 'requests', status: params.get('status') || '' };
  return { view: 'help', article: params.get('a') || '' };
}

export const href = {
  help: () => '#/',
  article: (id) => `#a=${encodeURIComponent(id)}`,
  contact: () => '#/contact',
  requests: (status = '') => (status ? `#/requests?status=${encodeURIComponent(status)}` : '#/requests'),
  thread: (id) => `#/requests/${encodeURIComponent(id)}`,
};

const emit = () => {
  const route = readRoute();
  listeners.forEach((fn) => fn(route));
};

export function onRoute(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

export function startRouter() {
  window.addEventListener('hashchange', emit);
  return readRoute();
}

export function go(hash) {
  if (location.hash === hash) {
    emit();
    return;
  }
  location.hash = hash;
}

export function quietly(hash) {
  if (location.hash === hash) return;
  history.replaceState(history.state, '', `${location.pathname}${location.search}${hash}`);
}
