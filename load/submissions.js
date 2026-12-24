import http from 'k6/http';
import { check, fail } from 'k6';
import encoding from 'k6/encoding';
import { Trend } from 'k6/metrics';

const api = __ENV.API_URL;
const password = __ENV.DEMO_PASSWORD;
const accounts = ['ana', 'bruno', 'davi'];
const phones = 20;

const store = new Trend('store_document', true);
const complete = new Trend('complete_inspection', true);
const submission = new Trend('submission', true);

export const options = {
  setupTimeout: '60s',
  scenarios: {
    phones: { executor: 'constant-vus', vus: phones, duration: __ENV.DURATION || '40s' },
  },
  thresholds: { submission: ['p(95)<500'], checks: ['rate==1'] },
  summaryTrendStats: ['min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max', 'count'],
};

const json = { 'Content-Type': 'application/json' };
const as = (token) => ({ headers: { ...json, Authorization: `Bearer ${token}` } });
const hex = (buffer) => [...new Uint8Array(buffer)].map((b) => b.toString(16).padStart(2, '0')).join('');
const bytes = (text) => Uint8Array.from([...encoding.b64decode(encoding.b64encode(text), 'std', 's')].map((c) => c.charCodeAt(0)));

function send(method, path, body, token) {
  const response = http.request(method, `${api}/api/v1${path}`, JSON.stringify(body), as(token));
  if (response.status >= 300) fail(`${method} ${path}: ${response.status} ${response.body}`);
  return response.json();
}

function signIn(name) {
  const response = http.post(
    `${api}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=local`,
    JSON.stringify({ email: `${name}@demo.test`, password, returnSecureToken: true }), { headers: json });
  return response.json('idToken');
}

export function setup() {
  const supervisor = signIn('carla');
  const checklist = send('POST', '/checklists', { name: `Load ${Date.now()}` }, supervisor).id;
  const items = [...Array(10).keys()].map((n) => ({ prompt: `Question ${n + 1}`, kind: 'pass_fail', required: true }));
  const draft = send('PUT', `/checklists/${checklist}/draft`, { version: 1, items }, supervisor);
  send('POST', `/checklists/${checklist}/publish`, { version: 1, revision: draft.draftRevision }, supervisor);
  const site = send('POST', '/sites', { name: 'Load', address: '1 Test Street' }, supervisor).id;
  const technicians = accounts.map((name) => {
    const token = signIn(name);
    return { token, id: http.get(`${api}/api/v1/me`, as(token)).json('id') };
  });
  const equipment = [...Array(phones).keys()].map((n) => {
    const id = send('POST', '/equipment', { name: `Load ${n}`, siteId: site, checklistId: checklist }, supervisor).id;
    const dueOn = new Date().toISOString().slice(0, 10);
    send('POST', '/assignments', { equipmentId: id, technicianId: technicians[n % accounts.length].id, dueOn }, supervisor);
    return id;
  });
  return { technicians, equipment, checklist };
}

let phone;

async function prepare(data) {
  const number = (__VU - 1) % phones;
  const technician = data.technicians[number % accounts.length];
  const key = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const publicKey = await crypto.subtle.exportKey('spki', key.publicKey);
  const device = send('POST', '/devices', { publicKey: encoding.b64encode(publicKey), model: `Load ${number}` }, technician.token);
  const phoneData = http.get(`${api}/api/v1/sync`, as(technician.token)).json();
  const equipment = phoneData.equipment.find((e) => e.id === data.equipment[number]);
  return {
    technician, key: key.privateKey, keySha256: device.keySha256, equipment,
    site: phoneData.sites.find((s) => s.id === equipment.siteId),
    checklist: phoneData.checklists.find((c) => c.checklistId === data.checklist),
  };
}

function toDer(signature) {
  const integer = (part) => {
    let start = 0;
    while (start < 31 && part[start] === 0) start++;
    const value = [...part.slice(start)];
    if (value[0] > 127) value.unshift(0);
    return [2, value.length, ...value];
  };
  const raw = new Uint8Array(signature);
  const body = [...integer(raw.slice(0, 32)), ...integer(raw.slice(32))];
  return new Uint8Array([48, body.length, ...body]).buffer;
}

export default async function (data) {
  phone ??= await prepare(data);
  const id = crypto.randomUUID();
  const now = new Date().toISOString();
  const document = JSON.stringify({
    formatVersion: 3, inspectionId: id, assignmentId: null, correctionOf: null,
    equipment: { id: phone.equipment.id, code: phone.equipment.code, name: phone.equipment.name, site: { id: phone.site.id, name: phone.site.name } },
    checklist: { versionId: phone.checklist.versionId, number: phone.checklist.number },
    technicianId: phone.technician.id, deviceKeySha256: phone.keySha256, startedAt: now, finishedAt: now, result: 'passed',
    answers: phone.checklist.items.map((item) => ({ itemId: item.id, prompt: item.prompt, value: 'pass', notApplicable: false, note: '', failed: false })),
    siteSignature: null, siteSignatureAbsence: 'Load test', files: [],
  });
  const content = bytes(document);
  const seal = toDer(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, phone.key, content));
  const headers = { Authorization: `Bearer ${phone.technician.token}`, 'X-Signature': encoding.b64encode(seal) };

  const stored = http.put(`${api}/api/v1/inspections/${id}`, content.buffer, { headers });
  const completed = http.post(`${api}/api/v1/inspections/${id}/complete`, null, { headers });
  store.add(stored.timings.duration);
  complete.add(completed.timings.duration);
  submission.add(stored.timings.duration + completed.timings.duration);
  const right = check(completed, { 'the server gives a receipt': (r) => r.status === 200 && r.json('receipt.sequence') > 0 });
  if (!right) console.error(`${stored.status} ${stored.body} / ${completed.status} ${completed.body}`);
}
