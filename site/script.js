/* ClipShot landing page. No dependencies. */
(function () {
  'use strict';

  var root = document.documentElement;
  root.classList.add('js');

  // ── Where is the repo? (works on <owner>.github.io/<repo>/ and falls back) ──
  var owner = 'ranasheikh11';
  var repo = 'clip_shot';
  var host = location.hostname.match(/^([^.]+)\.github\.io$/i);
  if (host) {
    owner = host[1];
    var first = location.pathname.split('/')[1];
    if (first) repo = first;
  }
  var repoUrl = 'https://github.com/' + owner + '/' + repo;
  var downloadBase = repoUrl + '/releases/latest/download/';

  document.querySelectorAll('[data-repo-link]').forEach(function (a) {
    var suffix = a.getAttribute('data-repo-link');
    a.href = repoUrl + (suffix ? '/' + suffix : '');
  });
  document.querySelectorAll('[data-asset]').forEach(function (a) {
    a.href = downloadBase + a.getAttribute('data-asset');
  });

  // ── Which system is this? ──
  var ua = navigator.userAgent || '';
  var plat = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || '';
  var touchy = (navigator.maxTouchPoints || 0) > 1;
  var mobile = /Android|iPhone|iPad|iPod/i.test(ua) || (/Mac/i.test(plat) && touchy);
  var os = 'other';
  if (!mobile) {
    if (/Mac/i.test(plat) || /Mac OS X/.test(ua)) os = 'mac';
    else if (/Win/i.test(plat)) os = 'win';
    else if (/Linux|X11|CrOS/i.test(plat + ua)) os = 'linux';
  }
  root.setAttribute('data-platform', os);

  var primary = {
    mac: ['for Mac', 'ClipShot-macOS.dmg'],
    win: ['for Windows', 'ClipShot-Windows-Setup.exe'],
    linux: ['for Linux', 'ClipShot-Linux-x64.deb']
  }[os];

  var heroBtn = document.getElementById('hero-dl');
  var heroLabel = document.getElementById('hero-os-label');
  if (primary && heroBtn && heroLabel) {
    heroLabel.textContent = primary[0];
    heroBtn.href = downloadBase + primary[1];
    var card = document.querySelector('.os[data-os="' + os + '"]');
    if (card) card.classList.add('is-you');
  } else if (mobile) {
    var fine = document.getElementById('hero-fine');
    if (fine) fine.textContent = 'ClipShot is made for computers. Open this page on your laptop to download it.';
    if (heroLabel) heroLabel.textContent = 'options';
  }

  // ── Show what the newest build is (rolling "latest" release) ──
  function fmtSize(bytes) {
    if (bytes > 1048576) return (bytes / 1048576).toFixed(bytes > 104857600 ? 0 : 1) + ' MB';
    return Math.max(1, Math.round(bytes / 1024)) + ' KB';
  }

  fetch('https://api.github.com/repos/' + owner + '/' + repo + '/releases/tags/latest', {
    headers: { Accept: 'application/vnd.github+json' }
  })
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (rel) {
      if (!rel || !rel.assets) return;
      var newest = 0;
      var byName = {};
      rel.assets.forEach(function (a) {
        byName[a.name] = a;
        newest = Math.max(newest, Date.parse(a.updated_at) || 0);
      });

      document.querySelectorAll('[data-size-for]').forEach(function (el) {
        var a = byName[el.getAttribute('data-size-for')];
        el.textContent = a ? fmtSize(a.size) : 'Not in the latest build yet';
      });

      var line = document.getElementById('version-line');
      if (line && rel.name) {
        var when = newest
          ? new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' }).format(new Date(newest))
          : '';
        line.innerHTML = '';
        line.appendChild(document.createTextNode('Newest build: ' + rel.name));
        if (when) {
          var span = document.createElement('span');
          span.textContent = ' · updated ' + when;
          line.appendChild(span);
        }
        line.hidden = false;
      }
    })
    .catch(function () { /* offline or rate-limited: the static links still work */ });

  // ── Copy buttons ──
  document.querySelectorAll('[data-copy]').forEach(function (box) {
    var btn = box.querySelector('button');
    var code = box.querySelector('code');
    if (!btn || !code) return;
    btn.addEventListener('click', function () {
      var text = code.textContent.trim();
      var done = function () {
        btn.textContent = 'Copied!';
        setTimeout(function () { btn.textContent = 'Copy'; }, 1600);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(done, done);
      } else {
        var ta = document.createElement('textarea');
        ta.value = text;
        document.body.appendChild(ta);
        ta.select();
        try { document.execCommand('copy'); } catch (e) { /* ignore */ }
        ta.remove();
        done();
      }
    });
  });

  // ── Gentle reveal on scroll ──
  var targets = document.querySelectorAll(
    '.how h2, .steps li, .feat, .also, .privacy-in, .download h2, .os, .use-grid, .tips, .help-cols, .faq dl'
  );
  if ('IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) {
        if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    targets.forEach(function (t) { t.classList.add('reveal'); io.observe(t); });
  }
})();
