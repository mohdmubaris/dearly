(function () {
  const root = document.documentElement;
  const accents = ['rose', 'sunset', 'orchid', 'ocean', 'mint', 'berry'];
  const media = window.matchMedia('(prefers-color-scheme: dark)');

  const read = (key) => {
    try {
      return localStorage.getItem(key);
    } catch (e) {
      return null;
    }
  };

  const write = (key, value) => {
    try {
      localStorage.setItem(key, value);
    } catch (e) {
      return;
    }
  };

  const mode = () => read('dearly-theme') || 'system';
  const accent = () => (accents.includes(read('dearly-accent')) ? read('dearly-accent') : 'rose');

  function apply() {
    const m = mode();
    const a = accent();
    root.dataset.theme = m === 'system' ? (media.matches ? 'dark' : 'light') : m;
    root.dataset.themeMode = m;
    if (a === 'rose') {
      delete root.dataset.accent;
    } else {
      root.dataset.accent = a;
    }
    document.dispatchEvent(new CustomEvent('dearly:theme', { detail: { mode: m, theme: root.dataset.theme, accent: a } }));
  }

  media.addEventListener('change', apply);

  window.DearlyTheme = {
    accents,
    get mode() {
      return mode();
    },
    get theme() {
      return root.dataset.theme;
    },
    get accent() {
      return accent();
    },
    setMode(value) {
      if (['light', 'dark', 'system'].includes(value)) {
        write('dearly-theme', value);
        apply();
      }
    },
    toggle() {
      this.setMode(root.dataset.theme === 'dark' ? 'light' : 'dark');
    },
    setAccent(value) {
      if (accents.includes(value)) {
        write('dearly-accent', value);
        apply();
      }
    },
  };

  apply();
})();
