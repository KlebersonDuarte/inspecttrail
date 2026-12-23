import init, { verifyPackage } from './inspecttrail_verifier.js';

const MAXIMUM_BYTES = 64 * 1024 * 1024;
const PAUSE = matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 280;

const find = (id) => document.getElementById(id);
const tag = find('tag');
const loading = init();
loading.catch(() => {});

const WARNINGS = {
  duplicate_assignment: 'This assignment was already completed by another inspection.',
  cancelled_assignment: 'The assignment was cancelled before this inspection arrived.',
  reassigned: 'The assignment had moved to another technician.',
  outdated_checklist: 'A newer version of the checklist already existed.',
  inactive_equipment: 'The equipment was inactive when this inspection arrived.',
  phone_clock_ahead: 'The clock of the phone was ahead of the server.',
  phone_clock_changed: 'The clock of the phone went back during the inspection.',
};

let ownKey = null;
let lastPackage = null;
let run = 0;

const wait = (time) => new Promise((resolve) => setTimeout(resolve, time));

function show(state, title, detail, stamp = '') {
  tag.dataset.state = state;
  find('title').textContent = title;
  find('detail').textContent = detail;
  find('stamp').textContent = stamp;
  find('stamp').hidden = !stamp;
  find('choose').textContent = state === 'waiting' ? 'Choose a file' : 'Check another file';
}

function describe(inspection) {
  const moment = (text) => new Date(text).toLocaleString('en', { dateStyle: 'medium', timeStyle: 'short' });
  const facts = [
    ['Equipment', `${inspection.equipmentCode}, ${inspection.equipmentName}`],
    ...(inspection.siteName ? [['Site', inspection.siteName]] : []),
    ['Result', inspection.result === 'passed' ? 'Passed' : 'Failed'],
    ['Finished, by the phone clock', moment(inspection.finishedAt)],
    ['Received by the server', moment(inspection.receivedAt)],
    ['Receipt', `Number ${inspection.receipt}`],
    ['Files', String(inspection.files)],
    ...inspection.flags.map((flag) => ['Warning', WARNINGS[flag] ?? flag]),
  ];
  find('facts').replaceChildren(...facts.flatMap(([name, value]) => {
    const [term, content] = [document.createElement('dt'), document.createElement('dd')];
    term.textContent = name;
    content.textContent = value;
    return [term, content];
  }));
  find('facts').hidden = false;
}

async function readServerKey() {
  if (ownKey) return ownKey;
  const answer = await fetch('/.well-known/inspecttrail-key.pem', { cache: 'no-store' });
  if (!answer.ok) throw new Error('key');
  return answer.text();
}

async function check(file) {
  const current = ++run;
  lastPackage = file;
  document.querySelectorAll('[data-result]').forEach((step) => delete step.dataset.result);
  find('facts').hidden = true;
  show('checking', 'Checking…', file.name);

  let report;
  try {
    if (file.size > MAXIMUM_BYTES) {
      report = { outcome: 'unreadable', passed: [] };
    } else {
      const [key, content] = await Promise.all([readServerKey(), file.arrayBuffer(), loading]);
      const answer = verifyPackage(new Uint8Array(content), key);
      if (!answer) {
        if (current === run) show('waiting', 'This key does not work', 'Choose the public key of the server, a PEM file.');
        return;
      }
      report = JSON.parse(answer);
    }
  } catch {
    if (current === run) show('waiting', 'The check did not start', 'The file or the server key could not be read. Try again.');
    return;
  }

  for (const [step, result] of [...report.passed.map((step) => [step, 'passed']), [report.failed, 'failed']]) {
    if (!step) continue;
    await wait(PAUSE);
    if (current !== run) return;
    document.querySelector(`[data-step="${step}"]`).dataset.result = result;
  }
  await wait(PAUSE);
  if (current !== run) return;

  if (report.outcome === 'authentic') {
    describe(report.inspection);
    show('authentic', 'Nothing was changed', 'This is the inspection that the technician sealed.', 'Authentic');
  } else if (report.outcome === 'changed') {
    show('changed', 'Do not trust this package', 'It is different from what the server received. See the check that failed.', 'Changed');
  } else {
    show('unreadable', 'This is not an evidence package', 'The file is damaged, was saved again by another program, or is something else.', 'Not checked');
  }
}

find('package').addEventListener('change', ({ target }) => {
  const [file] = target.files;
  target.value = '';
  if (file) check(file);
});

find('key').addEventListener('change', async ({ target }) => {
  const [file] = target.files;
  target.value = '';
  if (!file) return;
  run++;
  ownKey = file.size < 10_000 ? await file.text() : 'not a key';
  find('key-name').textContent = `Using ${file.name}`;
  if (lastPackage) check(lastPackage);
});

let before = 'waiting';
addEventListener('dragover', (event) => {
  event.preventDefault();
  if (tag.dataset.state !== 'over') before = tag.dataset.state;
  tag.dataset.state = 'over';
});
addEventListener('dragleave', (event) => {
  if (!event.relatedTarget) tag.dataset.state = before;
});
addEventListener('drop', (event) => {
  event.preventDefault();
  tag.dataset.state = before;
  const [file] = event.dataTransfer.files;
  if (file) check(file);
});
