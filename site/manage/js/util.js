const ESCAPES = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

export const esc = (value) => String(value ?? '').replace(/[&<>"']/g, (ch) => ESCAPES[ch]);

export class Safe {
  constructor(text) {
    this.text = text;
  }

  toString() {
    return this.text;
  }
}

export const raw = (text) => new Safe(String(text ?? ''));

function piece(value) {
  if (value === null || value === undefined || value === false || value === true) return '';
  if (value instanceof Safe) return value.text;
  if (Array.isArray(value)) return value.map(piece).join('');
  return esc(value);
}

export function html(strings, ...values) {
  let out = strings[0];
  for (let i = 0; i < values.length; i += 1) out += piece(values[i]) + strings[i + 1];
  return new Safe(out);
}

export function paint(node, content) {
  node.innerHTML = piece(content);
  return node;
}

export function make(content) {
  const holder = document.createElement('template');
  holder.innerHTML = piece(content).trim();
  return holder.content.firstElementChild;
}

export function on(root, type, selector, handler) {
  const listener = (event) => {
    const hit = event.target instanceof Element ? event.target.closest(selector) : null;
    if (hit && root.contains(hit)) handler(event, hit);
  };
  root.addEventListener(type, listener);
  return () => root.removeEventListener(type, listener);
}

let clock = () => Date.now();

export const setClock = (fn) => {
  clock = fn;
};

export const now = () => clock();

export const DAY = 86400000;

export const stamp = (value) => (value ? new Date(value).getTime() : 0);

const pad = (n) => String(n).padStart(2, '0');

export function dayKey(value) {
  const d = new Date(value);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

const dateFormat = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
const dayFormat = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short' });
const longFormat = new Intl.DateTimeFormat('en-GB', { weekday: 'long', day: 'numeric', month: 'long' });
const timeFormat = new Intl.DateTimeFormat('en-GB', { hour: '2-digit', minute: '2-digit' });
const numberFormat = new Intl.NumberFormat('en-GB');
const compactFormat = new Intl.NumberFormat('en-GB', { notation: 'compact', maximumFractionDigits: 1 });

export const fmtDate = (value) => (value ? dateFormat.format(new Date(value)) : 'Not set');
export const fmtDay = (value) => dayFormat.format(new Date(value));
export const fmtLong = (value) => longFormat.format(new Date(value));
export const fmtTime = (value) => timeFormat.format(new Date(value));
export const fmtDateTime = (value) => (value ? `${dateFormat.format(new Date(value))}, ${timeFormat.format(new Date(value))}` : 'Never');
export const fmtNum = (value) => numberFormat.format(Number(value) || 0);
export const fmtCompact = (value) => (Math.abs(Number(value) || 0) < 10000 ? fmtNum(value) : compactFormat.format(Number(value)));
export const plural = (count, one, many) => `${fmtNum(count)} ${Number(count) === 1 ? one : many}`;
export const percent = (part, whole) => (whole ? Math.round((part / whole) * 100) : 0);

export function ago(value) {
  if (!value) return 'Never';
  const seconds = Math.max(0, Math.round((now() - new Date(value).getTime()) / 1000));
  if (seconds < 45) return 'Just now';
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) return `${minutes} min ago`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return `${hours} ${hours === 1 ? 'hour' : 'hours'} ago`;
  const days = Math.round(hours / 24);
  if (days < 30) return `${days} ${days === 1 ? 'day' : 'days'} ago`;
  const months = Math.round(days / 30);
  if (months < 12) return `${months} ${months === 1 ? 'month' : 'months'} ago`;
  const years = Math.round(days / 365);
  return `${years} ${years === 1 ? 'year' : 'years'} ago`;
}

export function dayLabel(value) {
  const today = dayKey(now());
  const key = dayKey(value);
  if (key === today) return 'Today';
  if (key === dayKey(now() - DAY)) return 'Yesterday';
  return fmtDate(value);
}

export function initials(name, email) {
  const source = String(name || '').trim() || String(email || '').split('@')[0].replace(/[._-]+/g, ' ');
  const parts = source.split(/\s+/).filter(Boolean);
  if (!parts.length) return '?';
  const first = parts[0][0] || '';
  const second = parts.length > 1 ? parts[parts.length - 1][0] : '';
  return (first + second).toUpperCase();
}

export const firstName = (name) => String(name || '').trim().split(/\s+/)[0] || '';

export const clip = (text, size) => {
  const value = String(text ?? '');
  return value.length > size ? `${value.slice(0, size - 1).trimEnd()}…` : value;
};

export function debounce(fn, delay) {
  let timer = 0;
  const run = (...args) => {
    clearTimeout(timer);
    timer = setTimeout(() => fn(...args), delay);
  };
  run.cancel = () => clearTimeout(timer);
  return run;
}

export const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

export function rng(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function csvCell(value) {
  if (value === null || value === undefined) return '';
  if (typeof value === 'number') return String(value);
  let text = String(value);
  if (/^[=+\-@\t\r]/.test(text)) text = `'${text}`;
  return /[",\n\r]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

export function toCsv(columns, rows) {
  const lines = [columns.map((column) => csvCell(column.label)).join(',')];
  rows.forEach((row) => lines.push(columns.map((column) => csvCell(column.value(row))).join(',')));
  return lines.join('\r\n');
}

export function download(filename, text, type = 'text/csv;charset=utf-8') {
  const blob = new Blob(['﻿', text], { type });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = filename;
  document.body.append(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(url), 2000);
}

export async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (error) {
    return false;
  }
}

export function slugify(text) {
  return String(text || '')
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 48);
}

export function readStore(key, fallback) {
  try {
    const value = localStorage.getItem(key);
    return value ? JSON.parse(value) : fallback;
  } catch (error) {
    return fallback;
  }
}

export function writeStore(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch (error) {
    return false;
  }
  return true;
}
