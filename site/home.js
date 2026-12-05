(function () {
  const root = document.documentElement;
  const theme = window.DearlyTheme;
  const params = new URLSearchParams(window.location.search);
  const still = params.get('still') === '1';
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)');
  const hasObserver = 'IntersectionObserver' in window;

  const $ = (selector, scope) => (scope || document).querySelector(selector);
  const $$ = (selector, scope) => Array.from((scope || document).querySelectorAll(selector));
  const pad = (value) => String(value).padStart(2, '0');
  const calm = () => still || reduce.matches;

  root.classList.add('js');
  if (still) {
    root.classList.add('still');
  }

  if (theme) {
    const wantedTheme = params.get('theme');
    const wantedAccent = params.get('accent');
    if (wantedTheme === 'light' || wantedTheme === 'dark') {
      theme.setMode(wantedTheme);
    }
    if (wantedAccent && theme.accents.includes(wantedAccent)) {
      theme.setAccent(wantedAccent);
    }
  }

  function initReveal() {
    const items = $$('.reveal');
    if (calm() || !hasObserver) {
      items.forEach((el) => el.classList.add('in'));
      return;
    }
    const observer = new IntersectionObserver((entries) => {
      let order = 0;
      entries.forEach((entry) => {
        if (!entry.isIntersecting) {
          return;
        }
        const el = entry.target;
        observer.unobserve(el);
        window.setTimeout(() => el.classList.add('in'), Math.min(order, 8) * 70);
        order += 1;
      });
    }, { rootMargin: '0px 0px -6% 0px', threshold: 0.06 });
    items.forEach((el) => observer.observe(el));
  }

  function initCount() {
    const el = $('#days-count');
    if (!el) {
      return;
    }
    const end = Number(el.dataset.count) || 0;
    if (calm() || !hasObserver) {
      el.textContent = String(end);
      return;
    }
    el.textContent = '0';
    const run = () => {
      const began = performance.now();
      const length = 1900;
      const frame = (now) => {
        const t = Math.min(1, (now - began) / length);
        const eased = 1 - Math.pow(1 - t, 4);
        el.textContent = String(Math.round(end * eased));
        if (t < 1) {
          window.requestAnimationFrame(frame);
        }
      };
      window.requestAnimationFrame(frame);
    };
    const observer = new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) {
        observer.disconnect();
        run();
      }
    }, { threshold: 0.4 });
    observer.observe(el);
  }

  const preloader = $('#preloader');
  let started = false;

  function start() {
    if (started) {
      return;
    }
    started = true;
    if (preloader) {
      preloader.classList.add('done');
    }
    root.classList.add('ready');
    initReveal();
    initCount();
  }

  if (still) {
    start();
  } else {
    if (document.readyState === 'complete') {
      window.setTimeout(start, 400);
    } else {
      window.addEventListener('load', () => window.setTimeout(start, 400), { once: true });
    }
    window.setTimeout(start, 1900);
  }

  const track = $('#marquee-track');
  if (track && track.children.length === 1) {
    const copy = track.firstElementChild.cloneNode(true);
    copy.setAttribute('aria-hidden', 'true');
    track.appendChild(copy);
  }

  if (hasObserver) {
    const loops = new IntersectionObserver((entries) => {
      entries.forEach((entry) => entry.target.classList.toggle('is-off', !entry.isIntersecting));
    }, { rootMargin: '160px 0px' });
    $$('[data-loop]').forEach((el) => loops.observe(el));
  }

  document.addEventListener('visibilitychange', () => {
    root.classList.toggle('is-hidden', document.hidden);
  });

  const toggle = $('#theme-toggle');
  const swatches = $$('.sw');
  const modes = $$('.seg button');
  const accentName = $('#accent-name');
  const themeColor = $('#theme-color');

  function blend(hex, base, share) {
    const parse = (value) => [1, 3, 5].map((at) => parseInt(value.slice(at, at + 2), 16));
    const a = parse(hex);
    const b = parse(base);
    return '#' + a.map((part, i) => Math.round(part * share + b[i] * (1 - share)).toString(16).padStart(2, '0')).join('');
  }

  function syncTheme() {
    const dark = root.dataset.theme === 'dark';
    const accent = theme ? theme.accent : 'rose';
    if (toggle) {
      toggle.setAttribute('aria-label', dark ? 'Switch to light mode' : 'Switch to dark mode');
    }
    swatches.forEach((button) => {
      button.setAttribute('aria-pressed', String(button.dataset.accent === accent));
    });
    modes.forEach((button) => {
      button.setAttribute('aria-pressed', String(button.dataset.mode === (dark ? 'dark' : 'light')));
    });
    if (accentName) {
      accentName.textContent = accent.charAt(0).toUpperCase() + accent.slice(1);
    }
    if (themeColor) {
      const primary = getComputedStyle(root).getPropertyValue('--p').trim();
      if (/^#[0-9a-f]{6}$/i.test(primary)) {
        themeColor.setAttribute('content', dark ? blend(primary, '#0F0C10', 0.07) : blend(primary, '#FFFFFF', 0.05));
      }
    }
  }

  if (theme) {
    if (toggle) {
      toggle.addEventListener('click', () => theme.toggle());
    }
    swatches.forEach((button) => {
      button.addEventListener('click', () => theme.setAccent(button.dataset.accent));
    });
    modes.forEach((button) => {
      button.addEventListener('click', () => theme.setMode(button.dataset.mode));
    });
  }
  document.addEventListener('dearly:theme', syncTheme);
  syncTheme();

  const nav = $('#nav');
  const menuButton = $('#nav-menu');
  const navLinks = $$('#nav-links a');

  function setMenu(open) {
    nav.classList.toggle('open', open);
    menuButton.setAttribute('aria-expanded', String(open));
    menuButton.setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
  }

  if (nav && menuButton) {
    menuButton.addEventListener('click', () => setMenu(!nav.classList.contains('open')));
    navLinks.forEach((link) => link.addEventListener('click', () => setMenu(false)));
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && nav.classList.contains('open')) {
        setMenu(false);
        menuButton.focus();
      }
    });
    document.addEventListener('click', (event) => {
      if (nav.classList.contains('open') && !nav.contains(event.target)) {
        setMenu(false);
      }
    });
    window.matchMedia('(min-width: 961px)').addEventListener('change', (event) => {
      if (event.matches) {
        setMenu(false);
      }
    });
  }

  if (hasObserver) {
    const linkFor = new Map();
    navLinks.forEach((link) => {
      const href = link.getAttribute('href') || '';
      const target = href.charAt(0) === '#' && href.length > 1 ? $(href) : null;
      if (target) {
        linkFor.set(target, link);
      }
    });
    const spy = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) {
          return;
        }
        navLinks.forEach((link) => {
          link.classList.remove('on');
          link.removeAttribute('aria-current');
        });
        const link = linkFor.get(entry.target);
        if (link) {
          link.classList.add('on');
          link.setAttribute('aria-current', 'location');
        }
      });
    }, { rootMargin: '-45% 0px -50% 0px' });
    $$('main > section').forEach((section) => spy.observe(section));
  }

  const tapTitle = $('#tap-title');
  const tapSub = $('#tap-sub');
  const tapUse = $('#tap-use');
  const tapCard = $('#tap-card');
  const stage = $('.hero-stage');
  const taps = [
    ['A hug from Maya', 'Just now', '#i-hug'],
    ['A kiss from Maya', 'Just now', '#i-kiss'],
    ['Thinking of you', 'Maya, just now', '#i-thought'],
    ['A heart from Maya', 'Just now', '#i-heart'],
  ];
  let tapIndex = 0;

  if (tapCard && tapTitle && tapSub && tapUse && stage) {
    window.setInterval(() => {
      if (calm() || document.hidden || stage.classList.contains('is-off')) {
        return;
      }
      tapIndex = (tapIndex + 1) % taps.length;
      const next = taps[tapIndex];
      tapCard.classList.add('swap');
      window.setTimeout(() => {
        tapTitle.textContent = next[0];
        tapSub.textContent = next[1];
        tapUse.setAttribute('href', next[2]);
        tapCard.classList.remove('swap');
      }, 320);
    }, 4600);
  }

  const weekdays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  const clockYou = $('#clock-you');
  const clockMaya = $('#clock-maya');
  const metaYou = $('#clock-you-meta');
  const metaMaya = $('#clock-maya-meta');
  const countdownArt = $('.art-days');
  const unitEls = {};
  $$('[data-unit]').forEach((el) => {
    unitEls[el.dataset.unit] = el;
  });
  let ticked = false;

  function setText(el, text) {
    if (el && el.textContent !== text) {
      el.textContent = text;
      return true;
    }
    return false;
  }

  function setClock(el, date) {
    if (!el) {
      return;
    }
    const hours = pad(date.getHours());
    const minutes = pad(date.getMinutes());
    if (el.dataset.time === hours + minutes) {
      return;
    }
    el.dataset.time = hours + minutes;
    el.innerHTML = hours + '<span class="colon">:</span>' + minutes;
  }

  function setUnit(key, text) {
    const el = unitEls[key];
    if (!setText(el, text) || !ticked || calm() || !el.animate) {
      return;
    }
    if (document.hidden || (countdownArt && countdownArt.classList.contains('is-off'))) {
      return;
    }
    el.animate(
      [{ transform: 'translateY(-38%)', opacity: 0 }, { transform: 'none', opacity: 1 }],
      { duration: 460, easing: 'cubic-bezier(.2, .8, .2, 1)' }
    );
  }

  function tick() {
    const now = new Date();
    const there = new Date(now.getTime() + 4.5 * 60 * 60 * 1000);
    setClock(clockYou, now);
    setClock(clockMaya, there);
    setText(metaYou, weekdays[now.getDay()] + ', your local time');
    setText(metaMaya, weekdays[there.getDay()] + ', 4.5 hours ahead');

    let target = new Date(now.getFullYear(), 7, 12);
    if (target <= now) {
      target = new Date(now.getFullYear() + 1, 7, 12);
    }
    const left = Math.max(0, Math.floor((target - now) / 1000));
    setUnit('d', String(Math.floor(left / 86400)));
    setUnit('h', pad(Math.floor((left % 86400) / 3600)));
    setUnit('m', pad(Math.floor((left % 3600) / 60)));
    setUnit('s', pad(left % 60));
    ticked = true;
  }

  tick();
  window.setInterval(tick, 1000);

  const strip = $('#strip');
  const stripNav = $('.strip-nav');
  const stripPrev = $('#strip-prev');
  const stripNext = $('#strip-next');

  if (strip && stripNav && stripPrev && stripNext) {
    const stripState = () => {
      const max = strip.scrollWidth - strip.clientWidth;
      stripNav.hidden = max <= 4;
      stripPrev.setAttribute('aria-disabled', String(strip.scrollLeft <= 4));
      stripNext.setAttribute('aria-disabled', String(strip.scrollLeft >= max - 4));
    };
    const stripMove = (direction) => {
      strip.scrollBy({
        left: direction * Math.max(234, strip.clientWidth * 0.6),
        behavior: reduce.matches ? 'auto' : 'smooth',
      });
    };
    stripPrev.addEventListener('click', () => stripMove(-1));
    stripNext.addEventListener('click', () => stripMove(1));
    strip.addEventListener('scroll', stripState, { passive: true });
    window.addEventListener('resize', stripState);
    stripState();
  }

  const board = $('#ttt');
  const boardLine = $('#ttt-line');
  const boardStatus = $('#ttt-status');
  const boardReset = $('#ttt-reset');
  const cells = board ? $$('.cell', board) : [];
  const scoreEls = { you: $('#score-you'), draw: $('#score-draw'), cpu: $('#score-cpu') };
  const score = { you: 0, draw: 0, cpu: 0 };
  const cellNames = ['Top left', 'Top centre', 'Top right', 'Middle left', 'Centre', 'Middle right', 'Bottom left', 'Bottom centre', 'Bottom right'];
  const lines = [
    [0, 1, 2, 'r0'], [3, 4, 5, 'r1'], [6, 7, 8, 'r2'],
    [0, 3, 6, 'c0'], [1, 4, 7, 'c1'], [2, 5, 8, 'c2'],
    [0, 4, 8, 'd0'], [2, 4, 6, 'd1'],
  ];
  let grid = Array(9).fill('');
  let over = false;
  let busy = false;
  let cpuTimer = 0;

  function findWin(state) {
    for (const [a, b, c, id] of lines) {
      if (state[a] && state[a] === state[b] && state[a] === state[c]) {
        return { who: state[a], cells: [a, b, c], id };
      }
    }
    return null;
  }

  function paint() {
    cells.forEach((cell, i) => {
      const mark = grid[i];
      cell.classList.toggle('h', mark === 'h');
      cell.classList.toggle('o', mark === 'o');
      cell.setAttribute('aria-label', cellNames[i] + ', ' + (mark === 'h' ? 'your heart' : mark === 'o' ? 'computer' : 'empty'));
      cell.setAttribute('aria-disabled', String(Boolean(mark) || over || busy));
    });
    board.classList.toggle('over', over);
    board.classList.toggle('busy', busy);
  }

  function settle() {
    const win = findWin(grid);
    if (win) {
      over = true;
      win.cells.forEach((i) => cells[i].classList.add('win'));
      boardLine.dataset.line = win.id;
      boardLine.classList.toggle('lose', win.who === 'o');
      boardLine.classList.add('show');
      if (win.who === 'h') {
        score.you += 1;
        boardStatus.textContent = 'You won. Three hearts in a row.';
      } else {
        score.cpu += 1;
        boardStatus.textContent = 'The computer took this one.';
      }
    } else if (grid.every(Boolean)) {
      over = true;
      score.draw += 1;
      boardStatus.textContent = 'A draw. Well matched.';
    }
    if (over) {
      scoreEls.you.textContent = String(score.you);
      scoreEls.draw.textContent = String(score.draw);
      scoreEls.cpu.textContent = String(score.cpu);
    }
    return over;
  }

  function cpuMove() {
    const free = [];
    grid.forEach((mark, i) => {
      if (!mark) {
        free.push(i);
      }
    });
    const finishing = (who) => free.find((i) => {
      const trial = grid.slice();
      trial[i] = who;
      return Boolean(findWin(trial));
    });
    let choice = finishing('o');
    if (choice === undefined) {
      choice = finishing('h');
    }
    if (choice === undefined && free.includes(4) && Math.random() < 0.7) {
      choice = 4;
    }
    if (choice === undefined) {
      choice = free[Math.floor(Math.random() * free.length)];
    }
    grid[choice] = 'o';
    busy = false;
    if (!settle()) {
      boardStatus.textContent = 'Your turn. Place a heart.';
    }
    paint();
  }

  function play(i) {
    if (over || busy || grid[i]) {
      return;
    }
    grid[i] = 'h';
    if (!settle()) {
      busy = true;
      boardStatus.textContent = 'The computer is thinking.';
      cpuTimer = window.setTimeout(cpuMove, 520);
    }
    paint();
  }

  function resetBoard() {
    window.clearTimeout(cpuTimer);
    grid = Array(9).fill('');
    over = false;
    busy = false;
    cells.forEach((cell) => cell.classList.remove('win'));
    boardLine.classList.remove('show', 'lose');
    boardStatus.textContent = 'Your turn. Place a heart.';
    paint();
  }

  if (board && boardLine && boardStatus && cells.length === 9) {
    cells.forEach((cell, i) => {
      cell.addEventListener('click', () => play(i));
      cell.addEventListener('keydown', (event) => {
        const row = Math.floor(i / 3);
        const col = i % 3;
        let next = -1;
        if (event.key === 'ArrowRight' && col < 2) {
          next = i + 1;
        } else if (event.key === 'ArrowLeft' && col > 0) {
          next = i - 1;
        } else if (event.key === 'ArrowDown' && row < 2) {
          next = i + 3;
        } else if (event.key === 'ArrowUp' && row > 0) {
          next = i - 3;
        }
        if (next >= 0) {
          event.preventDefault();
          cells[next].focus();
        }
      });
    });
    if (boardReset) {
      boardReset.addEventListener('click', resetBoard);
    }
    paint();
  }

  $$('.qa').forEach((item) => {
    const button = $('.qa-btn', item);
    if (!button) {
      return;
    }
    button.addEventListener('click', () => {
      const open = !item.classList.contains('open');
      item.classList.toggle('open', open);
      button.setAttribute('aria-expanded', String(open));
    });
  });

  const year = $('#year');
  if (year) {
    year.textContent = String(new Date().getFullYear());
  }
})();
