(function () {
  'use strict';
  var currentPath = location.pathname.replace(/\/index\.html$/, '/');
  document.querySelectorAll('.site-nav a').forEach(function (link) {
    var href = link.getAttribute('href');
    if (!href || href.charAt(0) === '#') return;
    var target = new URL(href, location.href).pathname.replace(/\/index\.html$/, '/');
    if (target === currentPath) link.setAttribute('aria-current', 'page');
  });

  var toggle = document.querySelector('.nav-toggle');
  var nav = document.querySelector('.site-nav');
  if (toggle && nav) {
    toggle.addEventListener('click', function () {
      var open = nav.classList.toggle('open');
      toggle.setAttribute('aria-expanded', String(open));
    });
    nav.addEventListener('click', function (event) {
      if (event.target.closest('a')) {
        nav.classList.remove('open');
        toggle.setAttribute('aria-expanded', 'false');
      }
    });
  }

  var avatar = document.querySelector('.brand-avatar');
  if (avatar && window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    avatar.removeAttribute('autoplay');
    avatar.pause();
  }

  function showStatus(message) {
    var node = document.getElementById('copy-status');
    if (node) node.textContent = message;
  }
  function legacyCopy(text) {
    var area = document.createElement('textarea');
    area.value = text;
    area.setAttribute('readonly', '');
    area.style.position = 'fixed';
    area.style.opacity = '0';
    document.body.appendChild(area);
    area.select();
    var copied = false;
    try { copied = document.execCommand('copy'); } catch (_) { copied = false; }
    area.remove();
    return copied;
  }
  document.querySelectorAll('[data-copy]').forEach(function (button) {
    button.addEventListener('click', function () {
      var source = document.querySelector(button.getAttribute('data-copy'));
      if (!source) return;
      var text = source.textContent.trim();
      var message = button.getAttribute('data-copy-message') || '命令已复制。';
      var original = button.textContent;
      if (navigator.clipboard && window.isSecureContext) {
        navigator.clipboard.writeText(text).then(function () {
          showStatus(message);
          button.textContent = '已复制';
          setTimeout(function () { button.textContent = original; }, 1800);
        }).catch(function () {
          showStatus(legacyCopy(text) ? message : '自动复制失败，请长按上方命令手动复制。');
        });
      } else {
        showStatus(legacyCopy(text) ? message : '自动复制失败，请长按上方命令手动复制。');
      }
    });
  });

  var canvas = document.getElementById('matrix');
  if (canvas && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    var context = canvas.getContext('2d');
    var columns = [];
    function resize() {
      canvas.width = Math.floor(window.innerWidth / 22);
      canvas.height = Math.floor(window.innerHeight / 22);
      columns = Array(canvas.width).fill(0);
      context.font = '10px monospace';
    }
    function draw() {
      context.fillStyle = 'rgba(3,7,4,.16)';
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.fillStyle = '#55ff88';
      columns.forEach(function (value, index) {
        var next = value || Math.random() * 20;
        context.fillText(Math.random() > .5 ? '0' : '1', index * 22, next * 22);
        columns[index] = next > canvas.height || Math.random() > .975 ? 0 : next + 1;
      });
    }
    resize();
    window.addEventListener('resize', resize);
    window.setInterval(draw, 120);
  }
})();
