import { html, raw, paint, on, debounce, fmtNum } from '../../../manage/js/util.js';
import { toast, withBusy } from '../../../manage/js/ui.js';
import { icon } from '../icons.js';
import { CATEGORIES, CATEGORY_ICON, LIMITS } from '../labels.js';
import { rank, terms } from '../articles.js';
import { href, go } from '../router.js';
import { readSession, writeSession, dropSession } from '../util.js';
import { signInCard } from './signin.js';

const DRAFT_KEY = 'dearly-support-draft';
const NOISE = new Set(['dearly', 'app', 'apps', 'open', 'use', 'using', 'work', 'working', 'still', 'help', 'please', 'thank', 'thanks', 'hello', 'just', 'one', 'like', 'want', 'need', 'know', 'tried', 'try', 'any', 'all', 'some', 'also', 'been', 'into', 'about', 'more', 'other', 'than', 'then', 'very', 'would', 'could', 'should', 'problem', 'issue', 'question']);

function readDraft() {
  const draft = readSession(DRAFT_KEY, null);
  if (!draft || typeof draft !== 'object') return { category: 'Question', subject: '', body: '' };
  return {
    category: CATEGORIES.includes(draft.category) ? draft.category : 'Question',
    subject: typeof draft.subject === 'string' ? draft.subject.slice(0, LIMITS.subject) : '',
    body: typeof draft.body === 'string' ? draft.body.slice(0, LIMITS.message) : '',
  };
}

const hoursLine = (hours) => (hours ? `We reply ${hours}.` : 'We reply as soon as we can.');

export function mountContact(root, ctx) {
  let alive = true;

  paint(root, html`
    <div class="page narrow">
      <a class="back" href="${href.help()}">${icon('arrow-left', 16)}Help</a>
      <header class="page-head">
        <div>
          <h1 class="page-title display" tabindex="-1" data-title>Contact us</h1>
          <p class="page-sub">Tell us what is going on. We reply right here.</p>
        </div>
      </header>
      <div data-body></div>
    </div>`);

  const body = root.querySelector('[data-body]');

  if (!ctx.user) {
    body.append(signInCard(ctx, { title: 'Sign in to send a message' }));
    return {
      destroy() {
        alive = false;
      },
    };
  }

  const draft = readDraft();
  const user = ctx.user;

  paint(body, html`
    <div class="contact">
      <form class="card glass-strong form" novalidate data-form>
        ${ctx.demo ? html`<p class="demo-note">${icon('info', 16)}<span>Demo mode. Your message stays in this browser and is not sent.</span></p>` : ''}
        <fieldset class="field">
          <legend class="label">What is it about?</legend>
          <div class="choice-row">
            ${CATEGORIES.map((name) => html`
              <label class="choice">
                <input type="radio" name="category" value="${name}" ${name === draft.category ? raw('checked') : ''}>
                <span>${icon(CATEGORY_ICON[name] || 'help', 16)}${name}</span>
              </label>`)}
          </div>
        </fieldset>
        <div class="field">
          <label class="label" for="contact-subject">Subject</label>
          <input class="input" id="contact-subject" name="subject" maxlength="${LIMITS.subject}" autocomplete="off" placeholder="A few words, like: Reminders do not arrive" aria-describedby="contact-subject-left" required>
          <div class="count-line"><span data-left="subject" id="contact-subject-left"></span></div>
        </div>
        <div data-suggest></div>
        <div class="field">
          <label class="label" for="contact-body">Message</label>
          <textarea class="textarea" id="contact-body" name="body" rows="7" maxlength="${LIMITS.message}" placeholder="What happened, and what did you expect?" aria-describedby="contact-body-hint contact-body-left" required></textarea>
          <div class="count-line">
            <span id="contact-body-hint">Please do not share passwords.</span>
            <span data-left="body" id="contact-body-left"></span>
          </div>
        </div>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-foot">
          <p class="sending-as">
            <span>Sending as</span><strong>${user.email || user.name}</strong>
            ${ctx.demo ? '' : html`<button type="button" class="link-btn" data-signout>Not you? Sign out</button>`}
          </p>
          <button type="submit" class="btn btn-primary">${icon('send', 16)}Send message</button>
        </div>
      </form>
      <aside class="tips glass" aria-labelledby="tips-title">
        <h2 class="tips-title" id="tips-title">Good to know</h2>
        <ul class="tips-list">
          <li><span class="tip-icon">${icon('clock', 16)}</span><span data-hours>${hoursLine('')}</span></li>
          <li><span class="tip-icon">${icon('message', 16)}</span><span>Replies show up in My requests and in the app.</span></li>
          <li><span class="tip-icon">${icon('shield', 16)}</span><span>We never ask for your password, and we cannot see your notes, photos or places.</span></li>
          <li data-mail hidden><span class="tip-icon">${icon('mail', 16)}</span><span></span></li>
        </ul>
      </aside>
    </div>`);

  const form = body.querySelector('[data-form]');
  const subject = form.elements.subject;
  const message = form.elements.body;
  const submit = form.querySelector('[type="submit"]');
  const errorNode = form.querySelector('.form-error');
  const suggestNode = form.querySelector('[data-suggest]');
  let shownIds = '';
  let dirty = false;

  subject.value = draft.subject;
  message.value = draft.body;

  const category = () => {
    const picked = form.querySelector('input[name="category"]:checked');
    return picked ? picked.value : 'Question';
  };

  function syncLeft(field, key) {
    const node = form.querySelector(`[data-left="${key}"]`);
    const max = key === 'body' ? LIMITS.message : LIMITS[key];
    const left = max - field.value.length;
    node.textContent = `${fmtNum(left)} ${left === 1 ? 'character' : 'characters'} left`;
    node.classList.toggle('low', left <= max * 0.1);
    if (key === 'subject') node.hidden = left > 30;
  }

  const persist = () => {
    writeSession(DRAFT_KEY, { category: category(), subject: subject.value, body: message.value });
    dirty = false;
  };

  const save = debounce(persist, 250);

  const useful = (text) => terms(text).filter((word) => word.length > 2 && !NOISE.has(word));

  const suggest = debounce(async () => {
    const fromSubject = useful(subject.value);
    const words = fromSubject.length ? fromSubject : useful(message.value.slice(0, 160));
    const list = words.length ? await ctx.articles() : [];
    if (!alive) return;
    const found = words.length ? rank(list, words.join(' ')).filter((entry) => entry.score >= 14).slice(0, 3) : [];
    const ids = found.map((entry) => entry.article.id).join('|');
    if (ids === shownIds) return;
    shownIds = ids;
    paint(suggestNode, found.length ? html`
      <div class="suggest">
        <p class="suggest-head">${icon('book', 15)}These answers might help</p>
        <ul class="suggest-list">
          ${found.map(({ article }) => html`
            <li>
              <details class="suggest-item">
                <summary>${article.title}${icon('chevron-down', 16)}</summary>
                <p>${article.body} <a class="text-link" href="${href.article(article.id)}">Open in help</a></p>
              </details>
            </li>`)}
        </ul>
      </div>` : '');
  }, 320);

  const fail = (text, field) => {
    errorNode.textContent = text;
    errorNode.hidden = false;
    if (field) {
      field.setAttribute('aria-invalid', 'true');
      field.focus();
    }
  };

  syncLeft(subject, 'subject');
  syncLeft(message, 'body');
  if (subject.value || message.value) suggest();

  form.addEventListener('input', (event) => {
    const target = event.target;
    if (target.removeAttribute) target.removeAttribute('aria-invalid');
    if (target === subject) syncLeft(subject, 'subject');
    if (target === message) syncLeft(message, 'body');
    if (target === subject || target === message) suggest();
    dirty = true;
    save();
  });

  form.addEventListener('change', (event) => {
    if (event.target.name === 'category') {
      dirty = true;
      save();
    }
  });

  on(form, 'click', '[data-signout]', () => ctx.signOut());

  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    if (submit.disabled) return;
    errorNode.hidden = true;
    const title = subject.value.trim();
    const text = message.value.trim();
    if (!title) {
      fail('Add a short subject.', subject);
      return;
    }
    if (!text) {
      fail('Write your message.', message);
      return;
    }
    try {
      const result = await withBusy(submit, () => ctx.data.createTicket({ category: category(), subject: title, body: text }));
      save.cancel();
      suggest.cancel();
      dirty = false;
      dropSession(DRAFT_KEY);
      if (result.sent) {
        toast(ctx.demo ? 'Request saved in this browser' : 'Message sent. We will reply here.', 'ok');
      } else {
        ctx.drafts.set(result.ticket.id, text);
        toast('Your request was created, but the message did not send. It is waiting in the reply box.', 'bad');
      }
      ctx.refreshCount();
      go(href.thread(result.ticket.id));
    } catch (error) {
      fail(error.message || 'Something went wrong. Please try again.');
    }
  });

  ctx.notices().then((notices) => {
    if (!alive || !notices) return;
    const support = notices.support || {};
    body.querySelector('[data-hours]').textContent = hoursLine(support.hours);
    const mail = body.querySelector('[data-mail]');
    if (support.email) {
      paint(mail.lastElementChild, html`Or write to <a class="text-link" href="mailto:${support.email}">${support.email}</a>.`);
      mail.hidden = false;
    }
  });

  return {
    destroy() {
      alive = false;
      save.cancel();
      suggest.cancel();
      if (dirty) persist();
    },
  };
}
