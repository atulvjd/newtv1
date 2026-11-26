const scenes = {
  windows: { command: '“Open Notes and move it to the left.”', result: 'A little room for your next idea.', mode: 'Command mode', heading: 'Make room for<br>the good stuff.', task: 'Find a little focus' },
  focus: { command: '“Newt, run focus mode.”', result: 'Safari, Notes, and your volume. All set.', mode: 'Workflow complete', heading: 'A fresh start.<br>A clearer mind.', task: 'Your focus setup is ready' },
  dictate: { command: '“Good ideas deserve a little space to grow.”', result: 'Your words, right where you need them.', mode: 'Dictate mode', heading: 'Good ideas deserve<br>a little space to grow.', task: 'Catch a passing thought' }
};

document.querySelectorAll('button[data-scene]').forEach(button => {
  button.addEventListener('click', () => {
    const scene = scenes[button.dataset.scene];
    document.querySelectorAll('button[data-scene]').forEach(chip => {
      const selected = chip === button;
      chip.classList.toggle('active', selected);
      chip.setAttribute('aria-pressed', String(selected));
    });
    document.querySelector('.desktop-frame').dataset.scene = button.dataset.scene;
    document.querySelector('#demo-command').textContent = scene.command;
    document.querySelector('#demo-result').textContent = scene.result;
    document.querySelector('.panel-footer > span:first-child').replaceChildren(Object.assign(document.createElement('span'), {className: 'status-dot'}), document.createTextNode(scene.mode));
    document.querySelector('.note-content h3').innerHTML = scene.heading;
    const task = document.querySelector('.note-task');
    task.replaceChildren(Object.assign(document.createElement('span'), {className:'checked', textContent:'✓'}), document.createTextNode(scene.task));
  });
});

const finishes = {
  mint: ['#c6e0b5', '#9ab88c', 'A little mint.'],
  lavender: ['#d1c0e7', '#a599be', 'A little lilac.'],
  peach: ['#eac3a7', '#c3a58d', 'A little warmth.'],
  ice: ['#badfe6', '#8eb5bf', 'A little cool.']
};
document.querySelectorAll('[data-finish]').forEach(button => {
  button.addEventListener('click', () => {
    const [accent, soft, name] = finishes[button.dataset.finish];
    const playground = document.querySelector('.notch-playground');
    playground.style.setProperty('--studio-accent', accent);
    playground.style.setProperty('--studio-soft', soft);
    document.querySelector('.finish-name').textContent = name;
    document.querySelectorAll('[data-finish]').forEach(swatch => {
      swatch.classList.toggle('selected', swatch === button);
      swatch.setAttribute('aria-pressed', String(swatch === button));
    });
  });
});

document.querySelector('.studio-notch').addEventListener('click', event => {
  const button = event.currentTarget;
  const expanded = button.getAttribute('aria-expanded') !== 'true';
  button.setAttribute('aria-expanded', String(expanded));
  button.setAttribute('aria-label', `${expanded ? 'Collapse' : 'Expand'} notch preview`);
  document.querySelector('#studio-content').classList.toggle('collapsed', !expanded);
  document.querySelector('#studio-content').setAttribute('aria-hidden', String(!expanded));
});

const dialog = document.querySelector('#download-dialog');
document.querySelectorAll('[data-download]').forEach(button => {
  button.addEventListener('click', () => {
    closeMenu();
    dialog.showModal();
    document.body.classList.add('modal-open');
  });
});
document.querySelector('.dialog-close').addEventListener('click', () => dialog.close());
dialog.addEventListener('click', event => {
  if (event.target !== dialog) return;
  const bounds = dialog.getBoundingClientRect();
  if (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom) dialog.close();
});
dialog.addEventListener('close', () => document.body.classList.remove('modal-open'));

const menuToggle = document.querySelector('.menu-toggle');
const mobileNav = document.querySelector('#mobile-nav');
function closeMenu() {
  menuToggle.setAttribute('aria-expanded', 'false');
  menuToggle.setAttribute('aria-label', 'Open navigation');
  mobileNav.hidden = true;
}
menuToggle.addEventListener('click', () => {
  const expanded = menuToggle.getAttribute('aria-expanded') !== 'true';
  menuToggle.setAttribute('aria-expanded', String(expanded));
  menuToggle.setAttribute('aria-label', expanded ? 'Close navigation' : 'Open navigation');
  mobileNav.hidden = !expanded;
});
mobileNav.querySelectorAll('a').forEach(link => link.addEventListener('click', closeMenu));
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menuToggle.getAttribute('aria-expanded') === 'true') {
    closeMenu();
    menuToggle.focus();
  }
});
document.addEventListener('click', event => {
  if (!event.target.closest('.site-header')) closeMenu();
});
document.querySelector('#year').textContent = new Date().getFullYear();
