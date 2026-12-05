import { readStore, writeStore } from '../../manage/js/util.js';

const SEEN_KEY = 'dearly-support-seen';

export const stampOf = (value) => {
  const time = Date.parse(value || '');
  return Number.isFinite(time) ? time : 0;
};

export function uid() {
  if (window.crypto && typeof window.crypto.randomUUID === 'function') return window.crypto.randomUUID();
  const bytes = new Uint8Array(16);
  window.crypto.getRandomValues(bytes);
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

export const shortRef = (id) => String(id || '').replace(/-/g, '').slice(0, 6).toUpperCase();

export const domId = (value) => String(value || '').replace(/[^a-zA-Z0-9_-]/g, '-');

export const reduceMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

export const scrollMode = () => (reduceMotion() ? 'auto' : 'smooth');

export const coarsePointer = () => window.matchMedia('(pointer: coarse)').matches;

export function browserLabel() {
  const ua = navigator.userAgent || '';
  let browser = 'Browser';
  if (/Edg\//.test(ua)) browser = 'Edge';
  else if (/OPR\//.test(ua)) browser = 'Opera';
  else if (/Firefox\//.test(ua)) browser = 'Firefox';
  else if (/Chrome\//.test(ua)) browser = 'Chrome';
  else if (/Safari\//.test(ua)) browser = 'Safari';
  let system = '';
  if (/Android/.test(ua)) system = 'Android';
  else if (/iPhone|iPad|iPod/.test(ua)) system = 'iOS';
  else if (/Windows/.test(ua)) system = 'Windows';
  else if (/Mac OS X/.test(ua)) system = 'Mac';
  else if (/Linux/.test(ua)) system = 'Linux';
  return system ? `${browser} on ${system}` : browser;
}

export function dropStore(key) {
  try {
    localStorage.removeItem(key);
  } catch (error) {
    return false;
  }
  return true;
}

export function readSession(key, fallback) {
  try {
    const value = sessionStorage.getItem(key);
    return value ? JSON.parse(value) : fallback;
  } catch (error) {
    return fallback;
  }
}

export function writeSession(key, value) {
  try {
    sessionStorage.setItem(key, JSON.stringify(value));
  } catch (error) {
    return false;
  }
  return true;
}

export function dropSession(key) {
  try {
    sessionStorage.removeItem(key);
  } catch (error) {
    return false;
  }
  return true;
}

export const emptyNotices = () => ({
  announcements: [],
  maintenance: { on: false, message: '' },
  support: { email: '', hours: '' },
});

export const readSeen = () => {
  const seen = readStore(SEEN_KEY, {});
  return seen && typeof seen === 'object' ? seen : {};
};

export function markSeen(id, value) {
  const seen = readSeen();
  const next = Math.max(stampOf(value), stampOf(seen[id]));
  if (!next) return;
  seen[id] = new Date(next).toISOString();
  const keys = Object.keys(seen);
  if (keys.length > 200) keys.slice(0, keys.length - 200).forEach((key) => delete seen[key]);
  writeStore(SEEN_KEY, seen);
}

export const forgetSeen = () => dropStore(SEEN_KEY);

export const isNew = (ticket, seen = readSeen()) => ticket.status === 'pending' && stampOf(seen[ticket.id]) < stampOf(ticket.updated_at);
