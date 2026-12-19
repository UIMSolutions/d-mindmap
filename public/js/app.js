/*
 * Shared helpers for all pages: translations (window.MM.t), locale-aware dates,
 * dismissible help hints, confirmation of destructive forms, person avatar colours.
 */
(() => {
  'use strict';

  const catalogEl = document.getElementById('mm-i18n');
  let catalog = {};
  try { catalog = JSON.parse(catalogEl ? catalogEl.textContent : '{}'); } catch (_) { /* ignore */ }

  /** Translates a `js.*` key (without prefix); `{0}`, `{1}` … are replaced by the arguments. */
  function t(key, ...args) {
    const s = Object.prototype.hasOwnProperty.call(catalog, key) ? catalog[key] : key;
    return s.replace(/\{(\d+)\}/g, (m, i) => (args[i] !== undefined ? String(args[i]) : m));
  }

  const locale = document.documentElement.dataset.locale || document.documentElement.lang || undefined;

  const AVATAR_COLORS = ['#206bc4', '#d63939', '#2fb344', '#f76707', '#ae3ec9',
    '#17a2b8', '#f59f00', '#d6336c', '#74b816', '#4263eb'];

  /** Stable colour for a person id. */
  function personColor(id) {
    let h = 0;
    for (const ch of String(id)) h = (h * 31 + ch.codePointAt(0)) >>> 0;
    return AVATAR_COLORS[h % AVATAR_COLORS.length];
  }

  window.MM = { t, locale, personColor };

  // dates rendered by the server as ISO strings
  document.querySelectorAll('.js-date').forEach((el) => {
    const d = new Date(el.dataset.date);
    if (!isNaN(d)) el.textContent = d.toLocaleString(locale, { dateStyle: 'medium', timeStyle: 'short' });
  });

  // person avatars
  document.querySelectorAll('[data-person-id]').forEach((el) => {
    el.style.background = personColor(el.dataset.personId);
    el.style.color = '#fff';
  });

  // help hints can be dismissed permanently (per browser)
  const hintKey = (name) => `mm-hint-dismissed-${name}`;
  document.querySelectorAll('[data-hint]').forEach((el) => {
    try { if (localStorage.getItem(hintKey(el.dataset.hint))) el.remove(); } catch (_) { /* ignore */ }
  });
  document.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-dismiss-hint]');
    if (!b) return;
    try { localStorage.setItem(hintKey(b.dataset.dismissHint), '1'); } catch (_) { /* ignore */ }
    const hint = b.closest('[data-hint]');
    if (hint) hint.remove();
  });

  // forms with data-confirm ask before submitting (e.g. delete)
  document.addEventListener('submit', (e) => {
    const f = e.target;
    if (f.dataset && f.dataset.confirm && !window.confirm(f.dataset.confirm)) e.preventDefault();
  });
})();
