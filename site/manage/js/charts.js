import { html, paint, fmtNum, fmtCompact } from './util.js';
import { nextId } from './ui.js';

const round = (value) => Math.round(value * 10) / 10;
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
const unit = (value, noun) => `${fmtNum(value)} ${value === 1 ? noun.one : noun.many}`;

function scale(max) {
  const rough = Math.max(1, max) / 4;
  const power = 10 ** Math.floor(Math.log10(rough));
  const step = Math.max(1, [1, 2, 5, 10].find((m) => m * power >= rough) * power);
  const top = Math.max(step, Math.ceil(max / step) * step);
  const ticks = [];
  for (let value = 0; value <= top + step / 2; value += step) ticks.push(value);
  return { top, ticks };
}

function smooth(points) {
  const n = points.length;
  if (n < 3) return points.map((p, i) => `${i ? 'L' : 'M'} ${round(p[0])} ${round(p[1])}`).join(' ');
  const dx = [];
  const slope = [];
  for (let i = 0; i < n - 1; i += 1) {
    dx.push(points[i + 1][0] - points[i][0]);
    slope.push((points[i + 1][1] - points[i][1]) / dx[i]);
  }
  const m = [slope[0]];
  for (let i = 1; i < n - 1; i += 1) m.push(slope[i - 1] * slope[i] <= 0 ? 0 : (slope[i - 1] + slope[i]) / 2);
  m.push(slope[n - 2]);
  for (let i = 0; i < n - 1; i += 1) {
    if (slope[i] === 0) {
      m[i] = 0;
      m[i + 1] = 0;
    } else {
      const a = m[i] / slope[i];
      const b = m[i + 1] / slope[i];
      const reach = a * a + b * b;
      if (reach > 9) {
        const t = 3 / Math.sqrt(reach);
        m[i] = t * a * slope[i];
        m[i + 1] = t * b * slope[i];
      }
    }
  }
  let d = `M ${round(points[0][0])} ${round(points[0][1])}`;
  for (let i = 0; i < n - 1; i += 1) {
    const h = dx[i] / 3;
    d += ` C ${round(points[i][0] + h)} ${round(points[i][1] + m[i] * h)} ${round(points[i + 1][0] - h)} ${round(points[i + 1][1] - m[i + 1] * h)} ${round(points[i + 1][0])} ${round(points[i + 1][1])}`;
  }
  return d;
}

function frame(host, label) {
  host.classList.add('chart');
  host.setAttribute('role', 'group');
  host.setAttribute('aria-label', label);
  host.tabIndex = 0;
  paint(host, html`
    <div class="chart-plot"></div>
    <div class="chart-tip" hidden><strong></strong><span></span></div>
    <span class="sr-only" aria-live="polite"></span>`);
  const plot = host.querySelector('.chart-plot');
  const tip = host.querySelector('.chart-tip');
  const live = host.querySelector('.sr-only');
  return {
    plot,
    show(x, y, value, text) {
      tip.firstElementChild.textContent = value;
      tip.lastElementChild.textContent = text;
      tip.hidden = false;
      const w = tip.offsetWidth;
      const h = tip.offsetHeight;
      const left = clamp(x - w / 2, 2, Math.max(2, host.clientWidth - w - 2));
      const top = y - h - 12 < -4 ? y + 14 : y - h - 12;
      tip.style.transform = `translate(${round(left)}px, ${round(top)}px)`;
    },
    hide() {
      tip.hidden = true;
    },
    say(text) {
      live.textContent = text;
    },
    watch(draw) {
      let pending = 0;
      const observer = new ResizeObserver(() => {
        cancelAnimationFrame(pending);
        pending = requestAnimationFrame(draw);
      });
      observer.observe(host);
      draw();
      return () => {
        cancelAnimationFrame(pending);
        observer.disconnect();
      };
    },
  };
}

function wire(host, { count, locate, point, clear }) {
  let active = -1;
  const set = (index, announce) => {
    active = clamp(index, 0, count - 1);
    point(active, announce);
  };
  const reset = () => {
    active = -1;
    clear();
  };
  host.addEventListener('pointermove', (event) => {
    const index = locate(event);
    if (index === null) return;
    if (index < 0) reset();
    else set(index, false);
  });
  host.addEventListener('pointerleave', () => {
    if (document.activeElement !== host) reset();
  });
  host.addEventListener('focus', () => {
    if (active < 0 && host.matches(':focus-visible')) set(count - 1, true);
  });
  host.addEventListener('blur', reset);
  host.addEventListener('keydown', (event) => {
    const moves = { ArrowLeft: -1, ArrowUp: -1, ArrowRight: 1, ArrowDown: 1 };
    if (event.key in moves) {
      event.preventDefault();
      set(active < 0 ? count - 1 : active + moves[event.key], true);
    } else if (event.key === 'Home') {
      event.preventDefault();
      set(0, true);
    } else if (event.key === 'End') {
      event.preventDefault();
      set(count - 1, true);
    }
  });
  return {
    get active() {
      return active;
    },
  };
}

export function areaChart(host, { values, labels, details, noun, label }) {
  const ui = frame(host, label);
  const gradient = nextId('wash');
  const n = values.length;
  let geom = null;

  const state = wire(host, {
    count: n,
    locate(event) {
      if (!geom) return null;
      const rect = host.getBoundingClientRect();
      const ratio = (event.clientX - rect.left - geom.left) / geom.innerW;
      return clamp(Math.round(ratio * (n - 1)), 0, n - 1);
    },
    point(index, announce) {
      if (!geom) return;
      const svg = ui.plot.firstElementChild;
      const cross = svg.querySelector('.c-cross');
      const mark = svg.querySelector('.c-hover');
      const px = round(geom.x(index));
      const py = round(geom.y(values[index]));
      cross.setAttribute('x1', px);
      cross.setAttribute('x2', px);
      cross.setAttribute('visibility', 'visible');
      mark.setAttribute('cx', px);
      mark.setAttribute('cy', py);
      mark.setAttribute('visibility', 'visible');
      ui.show(px, py, unit(values[index], noun), details[index]);
      if (announce) ui.say(`${details[index]}: ${unit(values[index], noun)}`);
    },
    clear() {
      ui.hide();
      const svg = ui.plot.firstElementChild;
      if (!svg) return;
      svg.querySelector('.c-cross').setAttribute('visibility', 'hidden');
      svg.querySelector('.c-hover').setAttribute('visibility', 'hidden');
    },
  });

  function draw() {
    const width = host.clientWidth;
    const height = host.clientHeight;
    if (width < 80 || height < 80) return;
    const left = 36;
    const right = 16;
    const top = 12;
    const bottom = 28;
    const axis = scale(Math.max(...values));
    const innerW = width - left - right;
    const innerH = height - top - bottom;
    const floor = top + innerH;
    const x = (i) => left + (n > 1 ? (i / (n - 1)) * innerW : innerW / 2);
    const y = (v) => floor - (v / axis.top) * innerH;
    const line = smooth(values.map((v, i) => [x(i), y(v)]));
    const area = `${line} L ${round(x(n - 1))} ${round(floor)} L ${round(x(0))} ${round(floor)} Z`;
    const every = Math.max(1, Math.ceil(64 / (innerW / Math.max(1, n - 1))));
    paint(ui.plot, html`
      <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" aria-hidden="true" focusable="false">
        <defs>
          <linearGradient id="${gradient}" x1="0" y1="0" x2="0" y2="1">
            <stop class="wash-a" offset="0"/>
            <stop class="wash-b" offset="1"/>
          </linearGradient>
        </defs>
        ${axis.ticks.map((tick) => html`
          <line class="${tick === 0 ? 'c-axis' : 'c-grid'}" x1="${left}" x2="${width - right}" y1="${round(y(tick))}" y2="${round(y(tick))}"/>
          <text class="c-tick" x="${left - 8}" y="${round(y(tick) + 4)}" text-anchor="end">${fmtCompact(tick)}</text>`)}
        ${labels.map((text, i) => ((n - 1 - i) % every === 0
          ? html`<text class="c-tick" x="${round(x(i))}" y="${height - 8}" text-anchor="${i === n - 1 ? 'end' : 'middle'}">${text}</text>`
          : ''))}
        <path d="${area}" fill="url(#${gradient})"/>
        <path class="c-line" d="${line}"/>
        <line class="c-cross" x1="0" x2="0" y1="${top}" y2="${round(floor)}" visibility="hidden"/>
        <circle class="c-dot" cx="${round(x(n - 1))}" cy="${round(y(values[n - 1]))}" r="4"/>
        <circle class="c-dot c-hover" cx="0" cy="0" r="5" visibility="hidden"/>
      </svg>`);
    geom = { x, y, left, innerW };
    if (state.active >= 0) {
      const px = round(x(state.active));
      const py = round(y(values[state.active]));
      const svg = ui.plot.firstElementChild;
      svg.querySelector('.c-cross').setAttribute('x1', px);
      svg.querySelector('.c-cross').setAttribute('x2', px);
      svg.querySelector('.c-cross').setAttribute('visibility', 'visible');
      svg.querySelector('.c-hover').setAttribute('cx', px);
      svg.querySelector('.c-hover').setAttribute('cy', py);
      svg.querySelector('.c-hover').setAttribute('visibility', 'visible');
    }
  }

  return { destroy: ui.watch(draw) };
}

export function columnChart(host, { values, labels, details, noun, label }) {
  const ui = frame(host, label);
  const n = values.length;
  let geom = null;

  const mark = (index) => {
    const svg = ui.plot.firstElementChild;
    if (!svg) return;
    svg.querySelectorAll('.c-bar').forEach((bar) => bar.classList.toggle('on', Number(bar.dataset.i) === index));
    svg.classList.toggle('has-hover', index >= 0);
    const band = svg.querySelector('.c-band');
    if (index < 0 || !geom) {
      band.setAttribute('visibility', 'hidden');
      return;
    }
    band.setAttribute('x', round(geom.left + index * geom.band));
    band.setAttribute('visibility', 'visible');
  };

  const state = wire(host, {
    count: n,
    locate(event) {
      if (!geom) return null;
      const rect = host.getBoundingClientRect();
      return clamp(Math.floor((event.clientX - rect.left - geom.left) / geom.band), 0, n - 1);
    },
    point(index, announce) {
      if (!geom) return;
      mark(index);
      ui.show(geom.left + (index + 0.5) * geom.band, geom.y(values[index]), unit(values[index], noun), details[index]);
      if (announce) ui.say(`${details[index]}: ${unit(values[index], noun)}`);
    },
    clear() {
      ui.hide();
      mark(-1);
    },
  });

  function draw() {
    const width = host.clientWidth;
    const height = host.clientHeight;
    if (width < 80 || height < 80) return;
    const left = 40;
    const right = 8;
    const top = 12;
    const bottom = 28;
    const axis = scale(Math.max(...values));
    const innerW = width - left - right;
    const innerH = height - top - bottom;
    const floor = top + innerH;
    const band = innerW / n;
    const thick = clamp(band - 2, 2, 24);
    const y = (v) => floor - (v / axis.top) * innerH;
    const every = Math.max(1, Math.ceil(64 / band));
    const bar = (value, i) => {
      if (!value) return '';
      const bx = left + i * band + (band - thick) / 2;
      const by = y(value);
      const r = Math.min(4, thick / 2, floor - by);
      const d = `M ${round(bx)} ${round(floor)} V ${round(by + r)} Q ${round(bx)} ${round(by)} ${round(bx + r)} ${round(by)} H ${round(bx + thick - r)} Q ${round(bx + thick)} ${round(by)} ${round(bx + thick)} ${round(by + r)} V ${round(floor)} Z`;
      return html`<path class="c-bar" data-i="${i}" d="${d}"/>`;
    };
    paint(ui.plot, html`
      <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" aria-hidden="true" focusable="false">
        <rect class="c-band" x="0" y="${top}" width="${round(band)}" height="${round(innerH)}" rx="6" visibility="hidden"/>
        ${axis.ticks.map((tick) => html`
          <line class="${tick === 0 ? 'c-axis' : 'c-grid'}" x1="${left}" x2="${width - right}" y1="${round(y(tick))}" y2="${round(y(tick))}"/>
          <text class="c-tick" x="${left - 8}" y="${round(y(tick) + 4)}" text-anchor="end">${fmtCompact(tick)}</text>`)}
        ${labels.map((text, i) => ((n - 1 - i) % every === 0
          ? html`<text class="c-tick" x="${round(left + (i + 0.5) * band)}" y="${height - 8}" text-anchor="${i === n - 1 ? 'end' : 'middle'}">${text}</text>`
          : ''))}
        ${values.map(bar)}
      </svg>`);
    geom = { left, band, y };
    if (state.active >= 0) mark(state.active);
  }

  return { destroy: ui.watch(draw) };
}

export function rankedBars(host, { rows, noun, label }) {
  const ui = frame(host, label);
  const n = rows.length;
  const whole = rows.reduce((total, row) => total + row.value, 0);
  const peak = Math.max(1, ...rows.map((row) => row.value));
  let geom = null;

  const mark = (index) => {
    const svg = ui.plot.firstElementChild;
    if (!svg) return;
    const band = svg.querySelector('.c-band');
    if (index < 0 || !geom) {
      band.setAttribute('visibility', 'hidden');
      return;
    }
    band.setAttribute('y', round(index * geom.line));
    band.setAttribute('visibility', 'visible');
  };

  const state = wire(host, {
    count: n,
    locate(event) {
      if (!geom) return null;
      const rect = host.getBoundingClientRect();
      return clamp(Math.floor((event.clientY - rect.top) / geom.line), 0, n - 1);
    },
    point(index, announce) {
      if (!geom) return;
      mark(index);
      const share = whole ? Math.round((rows[index].value / whole) * 100) : 0;
      ui.show(geom.tipX(index), index * geom.line + 4, unit(rows[index].value, noun), `${rows[index].label}, ${share}% of all`);
      if (announce) ui.say(`${rows[index].label}: ${unit(rows[index].value, noun)}, ${share}% of all`);
    },
    clear() {
      ui.hide();
      mark(-1);
    },
  });

  function draw() {
    const width = host.clientWidth;
    if (width < 80) return;
    const stacked = width < 400;
    const line = stacked ? 46 : 30;
    const height = n * line;
    host.style.height = `${height}px`;
    const nameW = stacked ? 0 : clamp(width * 0.36, 120, 178);
    const figureW = 58;
    const reach = stacked ? width - 12 : width - nameW - figureW - 6;
    const start = stacked ? 6 : nameW;
    const thick = stacked ? 8 : 10;
    const item = (row, i) => {
      const top = i * line;
      const w = Math.max(row.value ? 3 : 0, (row.value / peak) * reach);
      const by = stacked ? top + 28 : top + (line - thick) / 2;
      const r = Math.min(4, w / 2);
      const d = `M ${round(start)} ${round(by)} H ${round(start + w - r)} Q ${round(start + w)} ${round(by)} ${round(start + w)} ${round(by + r)} V ${round(by + thick - r)} Q ${round(start + w)} ${round(by + thick)} ${round(start + w - r)} ${round(by + thick)} H ${round(start)} Z`;
      return html`
        <text class="c-name" x="6" y="${round(stacked ? top + 19 : top + line / 2 + 4.5)}">${row.label}</text>
        ${stacked ? html`<path class="c-track" d="M ${start} ${round(by)} H ${round(start + reach)} V ${round(by + thick)} H ${start} Z"/>` : ''}
        ${row.value ? html`<path class="c-bar on" d="${d}"/>` : ''}
        <text class="c-value" x="${round(stacked ? width - 6 : start + w + 8)}" y="${round(stacked ? top + 19 : top + line / 2 + 4.5)}" text-anchor="${stacked ? 'end' : 'start'}">${fmtNum(row.value)}</text>`;
    };
    paint(ui.plot, html`
      <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" aria-hidden="true" focusable="false">
        <rect class="c-band" x="0" y="0" width="${width}" height="${line}" rx="8" visibility="hidden"/>
        ${rows.map(item)}
      </svg>`);
    geom = {
      line,
      tipX: (index) => (stacked ? width / 2 : start + Math.max(40, ((rows[index].value / peak) * reach) / 2)),
    };
    if (state.active >= 0) mark(state.active);
  }

  return { destroy: ui.watch(draw) };
}

export function segmentedBar(host, { parts, noun, label, onActive = null }) {
  const ui = frame(host, label);
  const clip = nextId('pill');
  const shown = parts.filter((part) => part.value > 0);
  const whole = shown.reduce((total, part) => total + part.value, 0);
  let geom = null;

  const mark = (index) => {
    const svg = ui.plot.firstElementChild;
    if (!svg) return;
    svg.classList.toggle('has-hover', index >= 0);
    svg.querySelectorAll('.c-seg').forEach((seg) => seg.classList.toggle('on', Number(seg.dataset.i) === index));
    if (onActive) onActive(index >= 0 ? shown[index].key : null);
  };

  const state = wire(host, {
    count: shown.length,
    locate(event) {
      if (!geom || !shown.length) return null;
      const rect = host.getBoundingClientRect();
      const px = event.clientX - rect.left;
      const index = geom.edges.findIndex(([from, to]) => px >= from - 1 && px <= to + 1);
      return index;
    },
    point(index, announce) {
      if (!geom) return;
      mark(index);
      const part = shown[index];
      const share = Math.round((part.value / whole) * 100);
      const [from, to] = geom.edges[index];
      ui.show((from + to) / 2, 6, unit(part.value, noun), `${part.label}, ${share}%`);
      if (announce) ui.say(`${part.label}: ${unit(part.value, noun)}, ${share}%`);
    },
    clear() {
      ui.hide();
      mark(-1);
    },
  });

  function draw() {
    const width = host.clientWidth;
    if (width < 60) return;
    const height = 24;
    const thick = 8;
    const top = (height - thick) / 2;
    const gap = 2;
    const room = width - gap * Math.max(0, shown.length - 1);
    let cursor = 0;
    const edges = shown.map((part) => {
      const w = whole ? (part.value / whole) * room : 0;
      const edge = [cursor, cursor + w];
      cursor += w + gap;
      return edge;
    });
    paint(ui.plot, html`
      <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" aria-hidden="true" focusable="false">
        <defs><clipPath id="${clip}"><rect x="0" y="${top}" width="${width}" height="${thick}" rx="4"/></clipPath></defs>
        ${shown.length ? html`<g clip-path="url(#${clip})">
          ${shown.map((part, i) => html`<rect class="c-seg slot-${part.slot}" data-i="${i}" x="${round(edges[i][0])}" y="${top}" width="${round(edges[i][1] - edges[i][0])}" height="${thick}"/>`)}
        </g>` : html`<rect class="c-track" x="0" y="${top}" width="${width}" height="${thick}" rx="4"/>`}
      </svg>`);
    geom = { edges };
    if (state.active >= 0) mark(state.active);
  }

  return {
    destroy: ui.watch(draw),
    highlight(key) {
      const index = shown.findIndex((part) => part.key === key);
      const svg = ui.plot.firstElementChild;
      if (!svg) return;
      svg.classList.toggle('has-hover', index >= 0);
      svg.querySelectorAll('.c-seg').forEach((seg) => seg.classList.toggle('on', Number(seg.dataset.i) === index));
    },
  };
}
