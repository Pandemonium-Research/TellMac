// TellMac's site: scales the Mac screen to fit, and plays the pill's three scenes.
// Without JavaScript (or with reduced motion) the screen shows one still frame: the windows side by side, and the pill saying so.

(function () {
  const bezel = document.querySelector('.bezel');
  const screen = document.querySelector('.screen');
  const pill = document.querySelector('.pill');
  if (!bezel || !screen || !pill) return;

  // Fit the 960 × 600 screen into the bezel. On a phone, show only its top middle,
  // 440 × 330, where the pill is, so its words stay readable.
  function fit() {
    const w = bezel.clientWidth;
    const narrow = w < 640;
    const inset = Math.max(6, Math.round(w * 0.0115));
    const viewW = narrow ? 440 : 960, viewH = narrow ? 330 : 600;
    const s = (w - inset * 2) / viewW;
    screen.style.setProperty('--s', s.toFixed(4));
    screen.style.setProperty('--tx', (narrow ? -(960 - viewW) / 2 * s : 0).toFixed(1) + 'px');
    screen.style.left = inset + 'px';
    screen.style.top = inset + 'px';
    screen.style.clipPath = narrow ? `inset(0 ${(960 - viewW) / 2}px ${600 - viewH}px ${(960 - viewW) / 2}px round 0 0 12px 12px)` : '';
    bezel.style.aspectRatio = 'auto';
    bezel.style.height = Math.round(viewH * s + inset * 2) + 'px';
  }
  fit();
  new ResizeObserver(fit).observe(bezel);

  const how = {
    key: document.querySelector('.how-key'),
    hey: document.querySelector('.how-hey'),
    click: document.querySelector('.how-click'),
  };
  function show(which) {
    for (const k in how) how[k].classList.toggle('on', k === which);
  }
  show('key');

  const words = pill.querySelector('.words');
  const doneText = pill.querySelector('.face-done .done-text');
  const count = pill.querySelector('.count');
  const cancel = pill.querySelector('.pbtn-cancel');

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const set = (state) => { pill.dataset.state = state; };
  const held = (on) => how.key.classList.toggle('held', on);

  // ?frame=listening|done|answer|confirm holds one scene still: for pictures of the page.
  const frame = new URLSearchParams(location.search).get('frame');
  const frames = {
    listening: () => { screen.dataset.scene = 'mess'; show('key'); held(true); set('words'); words.innerHTML = '<span style="animation:none;opacity:1;transform:none">Put Safari and Notes side by side</span>'; },
    done: () => { screen.dataset.scene = 'snapped'; show('key'); set('done'); },
    answer: () => { screen.dataset.scene = 'mess'; show('hey'); set('answer'); },
    confirm: () => { screen.dataset.scene = 'mess'; show('click'); set('confirm'); },
  };
  if (frames[frame]) { frames[frame](); return; }

  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

  // Play only while the screen is on view and the tab is visible.
  let onView = false;
  const waiters = [];
  const wake = () => { if (onView && !document.hidden) while (waiters.length) waiters.shift()(); };
  new IntersectionObserver((e) => { onView = e[0].isIntersecting; wake(); }, { threshold: 0.25 }).observe(bezel);
  document.addEventListener('visibilitychange', wake);
  const whenVisible = () => (onView && !document.hidden) ? Promise.resolve() : new Promise((r) => waiters.push(r));

  async function say(text) {
    words.textContent = '';
    for (const w of text.split(' ')) {
      const span = document.createElement('span');
      span.textContent = w + '\u00a0';
      words.appendChild(span);
      await sleep(210);
    }
  }

  // 1 · Hold ⌥Space: arrange two windows.
  async function windows() {
    show('key'); held(true);
    set('listening'); await sleep(700);
    set('words'); await say('Put Safari and Notes side by side');
    await sleep(450); held(false); await sleep(150);
    doneText.textContent = 'Side by side';
    set('done'); screen.dataset.scene = 'snapped';
    await sleep(2800);
    set('idle'); await sleep(1000);
  }

  // 2 · "Hey Mac": a question, answered on the pill.
  async function battery() {
    show('hey');
    set('listening'); await sleep(900);
    set('words'); await say("Hey Mac, what's the battery percentage?");
    await sleep(700);
    set('answer'); await sleep(3800);
    set('idle'); await sleep(1000);
  }

  // 3 · Something risky: it waits for a click, and voice can't say yes.
  async function quitAll() {
    show('key'); held(true);
    set('listening'); await sleep(650);
    set('words'); await say('Quit all apps');
    await sleep(450); held(false); await sleep(150);
    count.textContent = '9';
    set('confirm'); show('click');
    for (let n = 9; n >= 6; n--) { count.textContent = String(n); await sleep(1000); }
    cancel.classList.add('pressed'); await sleep(240); cancel.classList.remove('pressed');
    set('cancelled'); await sleep(2000);
    set('idle');
    screen.dataset.scene = 'mess';
    await sleep(1600);
  }

  async function play() {
    screen.dataset.scene = 'mess';
    set('idle');
    await sleep(900);
    for (;;) {
      await whenVisible(); await windows();
      await whenVisible(); await battery();
      await whenVisible(); await quitAll();
    }
  }
  play();
})();
