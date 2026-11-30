/* Solving CAP - book layout behaviour.
   Everything here is optional: the page reads correctly without this file.
     1. theme toggle, remembered per reader
     2. the current chapter's H2s listed under it in the sidebar, with the
        heading in view highlighted
     3. a filter over the contents
     4. left / right arrow keys page between chapters
   The per-page work is exposed as window.bookInit so a single-page preview of
   this layout can re-run it after swapping the article; the site itself loads
   a fresh page per chapter and never needs to. */
(function () {
  'use strict';

  var root = document.documentElement;
  var observer = null;

  /* ---------------------------------------------------------------- theme */
  var toggle = document.getElementById('theme-toggle');
  if (toggle) {
    toggle.addEventListener('click', function () {
      var now = root.getAttribute('data-theme');
      if (!now) {
        var dark = window.matchMedia &&
                   window.matchMedia('(prefers-color-scheme: dark)').matches;
        now = dark ? 'dark' : 'light';
      }
      var next = now === 'dark' ? 'light' : 'dark';
      root.setAttribute('data-theme', next);
      try { localStorage.setItem('cap-theme', next); } catch (e) {}
    });
  }

  /* --------------------------------------------------------------- filter */
  var filter = document.getElementById('toc-filter');
  var empty = document.querySelector('.toc-empty');
  if (filter) {
    filter.addEventListener('input', function () {
      var q = filter.value.trim().toLowerCase();
      var shown = 0;
      [].forEach.call(document.querySelectorAll('.toc > li'), function (li) {
        var hit = !q || li.textContent.toLowerCase().indexOf(q) !== -1;
        li.hidden = !hit;
        if (hit) shown++;
      });
      if (empty) empty.hidden = shown !== 0;
    });
    filter.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') { filter.value = ''; filter.dispatchEvent(new Event('input')); }
    });
  }

  /* ------------------------------------------------------- keyboard pager */
  document.addEventListener('keydown', function (e) {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    var t = e.target;
    if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.isContentEditable)) return;
    var sel;
    if (e.key === 'ArrowLeft')  sel = '.nav-arrow.prev';
    if (e.key === 'ArrowRight') sel = '.nav-arrow.next';
    if (!sel) return;
    var a = document.querySelector(sel);
    if (a && !a.hidden) { e.preventDefault(); window.location.href = a.href; }
  });

  /* ---------------------------------------------- per-page: sub-contents  */
  function init() {
    if (observer) { observer.disconnect(); observer = null; }

    var subtoc = document.getElementById('subtoc');
    var heads = [].slice.call(document.querySelectorAll('#content article h2'));

    if (subtoc && heads.length) {
      subtoc.innerHTML = '';
      heads.forEach(function (h) {
        if (!h.id) {
          h.id = h.textContent.trim().toLowerCase()
                  .replace(/[^\wа-яё\s-]/gi, '')
                  .replace(/\s+/g, '-');
        }
        var li = document.createElement('li');
        var a = document.createElement('a');
        a.href = '#' + h.id;
        a.textContent = h.textContent;
        a.setAttribute('data-target', h.id);
        li.appendChild(a);
        subtoc.appendChild(li);
      });

      if ('IntersectionObserver' in window) {
        var links = {};
        [].forEach.call(subtoc.querySelectorAll('a'), function (a) {
          links[a.getAttribute('data-target')] = a;
        });
        var seen = {};
        observer = new IntersectionObserver(function (entries) {
          entries.forEach(function (e) {
            if (e.isIntersecting) seen[e.target.id] = 1; else delete seen[e.target.id];
          });
          var first = heads.filter(function (h) { return seen[h.id]; })[0];
          Object.keys(links).forEach(function (k) { links[k].classList.remove('here'); });
          if (first && links[first.id]) links[first.id].classList.add('here');
        }, { rootMargin: '-50px 0px -70% 0px' });
        heads.forEach(function (h) { observer.observe(h); });
      }
    }

    /* ------------------------------------------- sidebar scroll, restored */
    var side = document.getElementById('sidebar');
    if (!side) return;
    var active = side.querySelector('li.active');
    if (active) {
      var r = active.getBoundingClientRect();
      if (r.top < 60 || r.bottom > window.innerHeight - 40) {
        active.scrollIntoView({ block: 'center' });
      }
    }
  }

  var side = document.getElementById('sidebar');
  if (side) {
    try {
      var at = sessionStorage.getItem('cap-side-scroll');
      if (at !== null) side.scrollTop = parseInt(at, 10) || 0;
    } catch (e) {}
    window.addEventListener('beforeunload', function () {
      try { sessionStorage.setItem('cap-side-scroll', String(side.scrollTop)); } catch (e) {}
    });
  }

  window.bookInit = init;
  init();
})();
