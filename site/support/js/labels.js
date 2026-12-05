import { CATEGORIES, LEVEL_ICON, LEVEL_TONE } from '../../manage/js/labels.js';

export { CATEGORIES, LEVEL_ICON, LEVEL_TONE };

export const CATEGORY_ICON = {
  Question: 'help',
  Problem: 'tool',
  Account: 'user',
  Pairing: 'link',
  Idea: 'bulb',
};

export const STATUS_LABEL = {
  open: 'Open',
  pending: 'Answered',
  resolved: 'Solved',
  closed: 'Closed',
};

export const STATUS_TONE = { open: 'info', pending: '', resolved: 'ok', closed: 'mute' };

export const NOTE_TONE = { open: 'info', pending: 'accent', resolved: 'ok', closed: 'mute' };

export const NOTE_ICON = { open: 'clock', pending: 'message', resolved: 'check-circle', closed: 'lock' };

export const STATUS_NOTE = {
  open: 'We have your message and will reply here.',
  pending: 'We replied. Write back below, or mark it as solved.',
  resolved: 'Marked as solved. Write back if you still need help.',
  closed: 'This request is closed. Start a new one if you still need help.',
};

export const FILTERS = [
  ['', 'All'],
  ['open', 'Open'],
  ['pending', 'Answered'],
  ['solved', 'Solved'],
];

export const FILTER_KEYS = FILTERS.map(([key]) => key);

export function inFilter(ticket, filter) {
  if (filter === 'open') return ticket.status === 'open';
  if (filter === 'pending') return ticket.status === 'pending';
  if (filter === 'solved') return ticket.status === 'resolved' || ticket.status === 'closed';
  return true;
}

export const LIMITS = { subject: 120, message: 4000 };
