// MarkOut web app. Loaded by index.html.
'use strict';

var inputEl        = document.getElementById('input');
var previewEl      = document.getElementById('preview');
var statusEl       = document.getElementById('status-msg');
var countEl        = document.getElementById('word-count');
var copyBtn        = document.getElementById('copy-btn');
var toastEl        = document.getElementById('toast');
var removeCb       = document.getElementById('remove-subject-cb');
var subjectArea    = document.getElementById('subject-area');
var subjectPill    = document.getElementById('subject-pill');
var copySubjectBtn = document.getElementById('copy-subject-btn');
var themeBtn       = document.getElementById('theme-btn');

marked.setOptions({ breaks: true, gfm: true });

var savedTheme = localStorage.getItem('markout_theme') || 'light';
applyTheme(savedTheme);

function applyTheme(theme) {
  document.documentElement.setAttribute('data-theme', theme);
  themeBtn.textContent = theme === 'dark' ? '☀' : '☾';
}

themeBtn.addEventListener('click', function() {
  var cur  = document.documentElement.getAttribute('data-theme') || 'light';
  var next = cur === 'dark' ? 'light' : 'dark';
  applyTheme(next);
  localStorage.setItem('markout_theme', next);
});

removeCb.checked = localStorage.getItem('markout_remove_subject') !== '0';
removeCb.addEventListener('change', function() {
  localStorage.setItem('markout_remove_subject', removeCb.checked ? '1' : '0');
  render(inputEl.value);
});

var MD_PATTERNS = [
  /^#{1,6}\s/m, /\*\*[^*\n]+\*\*/, /\*[^*\n]+\*/, /__[^_\n]+__/,
  /^[\-\*\+]\s/m, /^\d+\.\s/m, /`[^`\n]+`/, /^```/m,
  /^\[.+\]\(.+\)/m, /^>\s/m, /\|.+\|/, /^---+\s*$/m,
];

function isMarkdown(text) {
  return MD_PATTERNS.some(function(p) { return p.test(text); });
}

function extractSubject(text) {
  var lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    if (!line.trim()) continue;
    var m = line.match(/^#{1,3}\s+(.+)/) || line.match(/^subject:\s*(.+)/i);
    if (m) return m[1].trim();
    break;
  }
  return null;
}

function stripSubjectLine(text) {
  return text.replace(/^([ \t]*\n)*(#{1,3} [^\n]+|subject:[^\n]+)\n?(\n)*/i, '').trimStart();
}

var currentSubject = null;

function setSubject(subject) {
  currentSubject = subject;
  if (subject) {
    subjectPill.textContent = subject;
    if (!subjectArea.classList.contains('visible')) {
      subjectArea.classList.add('visible');
    }
  } else {
    subjectArea.classList.remove('visible');
    subjectPill.textContent = '';
  }
}

var toastTimer;
function showToast(msg, type, ms) {
  type = type || 'success'; ms = ms || 2400;
  toastEl.textContent = msg;
  toastEl.className = 'show ' + type;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(function() { toastEl.className = ''; }, ms);
}

function setStatus(msg, type) {
  statusEl.textContent = msg;
  statusEl.className = type || '';
}

async function copyAsRichText(html, plain) {
  var item = new ClipboardItem({
    'text/html':  new Blob([html],  { type: 'text/html'  }),
    'text/plain': new Blob([plain], { type: 'text/plain' })
  });
  await navigator.clipboard.write([item]);
}

var lastHtml = '';
var lastBodyText = '';

function render(text) {
  if (!text.trim()) {
    previewEl.innerHTML = '<span class="empty-hint">Preview appears here after you paste</span>';
    copyBtn.disabled = true; lastHtml = ''; lastBodyText = '';
    countEl.textContent = ''; setStatus('Ready'); setSubject(null);
    return;
  }

  var words = text.trim().split(/\s+/).filter(Boolean).length;
  countEl.textContent = words + ' word' + (words === 1 ? '' : 's');

  var bodyText = text;
  var hasSubject = false;

  if (removeCb.checked) {
    var subject = extractSubject(text);
    setSubject(subject);
    if (subject) { hasSubject = true; bodyText = stripSubjectLine(text); }
  } else {
    setSubject(null);
  }

  if (!hasSubject && !isMarkdown(text)) {
    previewEl.innerHTML = '<span class="empty-hint">No Markdown detected</span>';
    copyBtn.disabled = true; lastHtml = ''; lastBodyText = '';
    setStatus('No Markdown syntax found', 'warn');
    return;
  }

  // Sanitize before the HTML reaches the page or the clipboard.
  lastHtml = DOMPurify.sanitize(marked.parse(bodyText));
  lastBodyText = bodyText;
  previewEl.innerHTML = lastHtml;
  copyBtn.disabled = false;
}

async function doCopy() {
  if (!lastHtml) return;
  try {
    await copyAsRichText(lastHtml, lastBodyText);
    setStatus('Rich text copied — paste into Outlook', 'success');
    showToast('Copied as rich text ✓');
  } catch (err) {
    setStatus('Clipboard blocked — check browser permissions', 'error');
    showToast('Copy failed — check permissions', 'error', 3500);
  }
}

copySubjectBtn.addEventListener('click', async function() {
  if (!currentSubject) return;
  try {
    await navigator.clipboard.writeText(currentSubject);
    showToast('Subject copied ✓');
  } catch (err) { showToast('Copy failed', 'error', 3000); }
});

inputEl.addEventListener('paste', function() {
  setTimeout(async function() {
    render(inputEl.value);
    if (lastHtml) await doCopy();
  }, 0);
});

inputEl.addEventListener('input', function() { render(inputEl.value); });
copyBtn.addEventListener('click', doCopy);
