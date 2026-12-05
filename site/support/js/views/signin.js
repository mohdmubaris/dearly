import { html, make } from '../../../manage/js/util.js';
import { withBusy } from '../../../manage/js/ui.js';
import { icon } from '../icons.js';

let serial = 0;

export function signInCard(ctx, { title, text = 'Use the same email and password as the Dearly app.' }) {
  serial += 1;
  const id = `signin-${serial}`;
  const node = make(html`
    <section class="signin glass-strong" aria-labelledby="${id}-title">
      <span class="signin-icon">${icon('lock', 22)}</span>
      <div>
        <h2 class="signin-title" id="${id}-title">${title}</h2>
        <p class="signin-text">${text}</p>
      </div>
      <form class="signin-form" novalidate>
        <div class="field">
          <label class="label" for="${id}-email">Email</label>
          <input class="input" id="${id}-email" type="email" name="email" autocomplete="username" inputmode="email" autocapitalize="off" spellcheck="false" required>
        </div>
        <div class="field">
          <label class="label" for="${id}-password">Password</label>
          <div class="pw">
            <input class="input" id="${id}-password" type="password" name="password" autocomplete="current-password" required>
            <button type="button" class="pw-toggle" data-reveal aria-label="Show password" aria-controls="${id}-password">Show</button>
          </div>
        </div>
        <p class="form-error" role="alert" hidden></p>
        <button type="submit" class="btn btn-primary">Sign in</button>
      </form>
      <div class="notes">
        <p class="note">${icon('lock', 15)}<span>Forgot your password? Reset it in the app, then sign in here.</span></p>
        <p class="note">${icon('heart', 15)}<span>New to Dearly? <a class="text-link" href="../app/">Create your account in the app</a>.</span></p>
      </div>
    </section>`);

  const form = node.querySelector('form');
  const email = form.elements.email;
  const password = form.elements.password;
  const reveal = node.querySelector('[data-reveal]');
  const submit = form.querySelector('[type="submit"]');
  const errorNode = node.querySelector('.form-error');

  const showError = (message, field) => {
    errorNode.textContent = message;
    errorNode.hidden = false;
    if (field) {
      field.setAttribute('aria-invalid', 'true');
      field.focus();
    }
  };

  form.addEventListener('input', (event) => {
    if (event.target.removeAttribute) event.target.removeAttribute('aria-invalid');
  });

  reveal.addEventListener('click', () => {
    const show = password.type === 'password';
    password.type = show ? 'text' : 'password';
    reveal.textContent = show ? 'Hide' : 'Show';
    reveal.setAttribute('aria-label', show ? 'Hide password' : 'Show password');
  });

  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    if (submit.disabled) return;
    errorNode.hidden = true;
    const address = email.value.trim();
    if (!address) {
      showError('Enter your email.', email);
      return;
    }
    if (!password.value) {
      showError('Enter your password.', password);
      return;
    }
    try {
      const user = await withBusy(submit, () => ctx.data.signIn(address, password.value));
      if (!user) throw new Error('Something went wrong. Please try again.');
      ctx.setUser(user);
    } catch (error) {
      password.value = '';
      showError(error.message || 'Something went wrong. Please try again.', password);
    }
  });

  return node;
}
