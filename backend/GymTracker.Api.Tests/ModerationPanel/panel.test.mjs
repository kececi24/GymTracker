import test from 'node:test';
import assert from 'node:assert/strict';
import {casePatch, staffApi, ApiError} from '../../GymTracker.Api/wwwroot/admin/moderation/queue.mjs';
import {mountDesk} from '../../GymTracker.Api/wwwroot/admin/moderation/panel.mjs';

test('only sends the change, controlled reason and current case version', () => {
  const row = {status: 'open', version: 4, assignee: null};
  assert.deepEqual(casePatch(row, {status:'inReview', assignee:'staff-b', decisionReason:'triage'}), {
    version:4, decisionReason:'triage', assignee:'staff-b', status:'inReview',
  });
  assert.deepEqual(casePatch({...row, assignee:'a'}, {status:'open', assignee:'', decisionReason:'assignment'}), {
    version:4, decisionReason:'assignment', unassign:true,
  });
  assert.throws(() => casePatch(row, {status:'resolved', disposition:'noAction', decisionReason:'triage'}));
  assert.throws(() => casePatch(row, {status:'open', assignee:'', decisionReason:'triage'}));
});

test('resolving or escalating enforces a controlled disposition and reason', () => {
  const row = {status:'inReview', version:2};
  assert.throws(() => casePatch(row, {status:'resolved', decisionReason:'duplicate', disposition:'escalate'}));
  assert.throws(() => casePatch(row, {status:'resolved', decisionReason:'', disposition:'noAction'}));
  assert.throws(() => casePatch(row, {status:'resolved', decisionReason:'triage', disposition:'noAction'}), /decision reason/);
  assert.throws(() => casePatch(row, {status:'escalated', decisionReason:'assignment'}), /decision reason/);
  assert.deepEqual(casePatch(row, {status:'resolved', decisionReason:'duplicate', disposition:'noAction'}), {
    status:'resolved', version:2, decisionReason:'duplicate', disposition:'noAction',
  });
  assert.equal(casePatch(row, {status:'escalated', decisionReason:'safetyEscalation'}).disposition, 'escalate');
  assert.equal(casePatch({...row, status:'escalated'}, {status:'escalated', assignee:'staff-b', decisionReason:'assignment'}).assignee, 'staff-b');
  assert.throws(() => casePatch({status:'resolved', version:3}, {status:'inReview', decisionReason:'triage'}));
});

test('API uses server-side checks, structured filters and no credential caching', async () => {
  const calls = [];
  const api = staffApi(async () => 'synthetic', async (url, init) => {
    calls.push({url, init});
    return {ok:true, json:async () => ({items:[], total:0})};
  });
  await api.list({source:'coach', status:'inReview', assignee:'staff a'}, 20);
  const {url, init} = calls[0];
  const u = new URL(url, 'https://example.test');
  assert.equal(u.pathname, '/api/admin/moderation/reports');
  assert.equal(u.searchParams.get('source'), 'coach');
  assert.equal(u.searchParams.get('assignee'), 'staff a');
  assert.equal(u.searchParams.get('offset'), '20');
  assert.equal(init.headers.Authorization, 'Bearer synthetic');
  assert.equal(init.cache, 'no-store');
  assert.equal(init.redirect, 'error');
  await assert.rejects(staffApi(async () => null, () => assert.fail('no identity')).permissions(), {status:401});
  await assert.rejects(staffApi(async () => 'synthetic', async () => ({ok:false, status:403})).list({}), {status:403});
});

// Minimal DOM for controller-only tests. The production UI never exposes an
// injected identity, fixture token or test API on window.
class Element {
  children = []; listeners = {}; dataset = {}; attributes = {}; textContent = ''; value = ''; hidden = false;
  addEventListener(k, f) { this.listeners[k] = f; }
  fire(k) { return this.listeners[k]?.({preventDefault() {}}); }
  replaceChildren(...children) { this.children = children; }
  append(...children) { this.children.push(...children); }
  reset() { this.fire('reset'); }
  querySelectorAll() { return []; }
  focus() {}
  setAttribute(k, v) { this.attributes[k] = v; }
  removeAttribute(k) { delete this.attributes[k]; }
}
function documentStub() {
  const nodes = new Map();
  const get = id => {
    if (!nodes.has(id)) nodes.set(id, new Element());
    return nodes.get(id);
  };
  for (const id of ['desk','case-content','action-form','sign-out']) get(id).hidden = true;
  return {getElementById:get, createElement:() => new Element()};
}
const identity = {signIn: async () => () => 'synthetic', signOut: async () => {}};

test('ordinary member is denied: queue/data remain absent, the UI does not ask for reports', async () => {
  const doc = documentStub(), get = doc.getElementById;
  const desk = mountDesk(doc, () => ({
    permissions:async () => { throw new ApiError(403); },
    list:() => assert.fail('denied identity may not start a queue read'),
  }));
  desk.ready(identity);
  await get('sign-in').fire('click');
  assert.equal(get('desk').hidden, true);
  assert.equal(get('cases').children.length, 0);
  assert.match(get('notice').textContent, /does not have permission/);
});

test('read-only staff can inspect, but cannot see or use the action form', async () => {
  const doc = documentStub(), get = doc.getElementById;
  const row = {id:'synth-1', source:'ugc', targetType:'groupMessage', status:'open'};
  let updated = false;
  const desk = mountDesk(doc, () => ({
    permissions:async () => ({canModerate:false}),
    list:async () => ({items:[row], total:1}),
    detail:async () => row,
    assignees:() => assert.fail('read-only role did not request the assignee directory'),
    update:async () => { updated = true; },
  }));
  desk.ready(identity);
  await get('sign-in').fire('click');
  await get('cases').children[0].children[0].fire('click');
  assert.equal(get('case-content').hidden, false);
  assert.equal(get('action-form').hidden, true);
  await get('action-form').fire('submit');
  assert.equal(updated, false);
});

test('late case response after sign-out cannot repopulate sensitive details', async () => {
  const doc = documentStub(), get = doc.getElementById;
  const row = {id:'synth-1', source:'coach', targetType:'coachResponse', status:'open'};
  let release;
  const desk = mountDesk(doc, () => ({
    permissions:async () => ({canModerate:true}), assignees:async () => ({items:[{id:'staff-a'}]}),
    list:async () => ({items:[row], total:1}), detail:() => new Promise(res => { release = res; }),
  }));
  desk.ready(identity);
  await get('sign-in').fire('click');
  const lookup = get('cases').children[0].children[0].fire('click');
  await get('sign-out').fire('click');
  release(row); await lookup;
  assert.equal(get('desk').hidden, true);
  assert.equal(get('case-content').hidden, true);
  assert.equal(get('facts').children.length, 0);
});

test('limited preview is opt-in and erased when the next record is opened', async () => {
  const doc = documentStub(), get = doc.getElementById;
  const rows = [
    {id:'group', source:'ugc', targetType:'groupMessage', status:'inReview'},
    {id:'coach', source:'coach', targetType:'coachResponse', status:'open'},
  ];
  let previews = 0;
  const desk = mountDesk(doc, () => ({
    permissions:async () => ({canModerate:true}), assignees:async () => ({items:[]}),
    list:async () => ({items:rows, total:2}), detail:async id => rows.find(r => r.id === id),
    preview:async id => { assert.equal(id, 'group'); previews++; return {excerpt:'synthetic text', truncated:false}; },
  }));
  desk.ready(identity);
  await get('sign-in').fire('click');
  await get('cases').children[0].children[0].fire('click');
  assert.equal(previews, 0);
  await get('preview-button').fire('click');
  assert.equal(get('excerpt').textContent, 'synthetic text');
  await get('cases').children[1].children[0].fire('click');
  assert.equal(get('preview-box').hidden, true);
  assert.equal(get('excerpt').textContent, '');
  await get('preview-button').fire('click');
  assert.equal(previews, 1);
});

test('stale case version refreshes instead of silently replaying the decision', async () => {
  const doc = documentStub(), get = doc.getElementById;
  const row = {id:'synth-2', source:'ugc', targetType:'groupMessage', status:'inReview', version:1};
  let reads = 0, writes = 0;
  const desk = mountDesk(doc, () => ({
    permissions:async () => ({canModerate:true}), assignees:async () => ({items:[]}),
    list:async () => ({items:[row], total:1}), detail:async () => ({...row, version:++reads}),
    update:async (_id, body) => { writes++; assert.equal(body.version, 1); throw new ApiError(409); },
  }));
  desk.ready(identity);
  await get('sign-in').fire('click');
  await get('cases').children[0].children[0].fire('click');
  get('action-status').value = 'resolved'; get('disposition').value = 'noAction';
  get('decision-reason').value = 'duplicate'; await get('action-form').fire('submit');
  assert.equal(reads, 2); assert.equal(writes, 1);
  assert.match(get('notice').textContent, /Another moderator/);
});
