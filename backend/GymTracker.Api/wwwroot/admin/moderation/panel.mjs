import {ApiError, staffApi, casePatch, describe, SOURCE, STATUS, DISPOSITION, DECISION, NEXT, PAGE_SIZE} from './queue.mjs';

export function mountDesk(doc, makeApi = staffApi) {
  const el = id => doc.getElementById(id);
  let login, api, canModerate = false, assignees = [], selected, filter = {}, offset = 0;
  // Invalidate old responses on sign-out, navigation, filter changes and retries.
  let session = 0, page = 0, record = 0;
  const message = text => { el('notice').textContent = text; };
  function option(value, text) {
    const node = doc.createElement('option');
    node.value = value; node.textContent = text;
    return node;
  }
  function options(id, entries, blank) {
    const nodes = blank !== undefined ? [option('', blank)] : [];
    for (const [value, text] of Object.entries(entries)) nodes.push(option(value, text));
    el(id).replaceChildren(...nodes);
  }
  function resetDetail() {
    record++; selected = undefined;
    el('case-content').hidden = true;
    el('action-form').hidden = true;
    el('detail-hint').textContent = 'Select a report to review its limited case context.';
    el('facts').replaceChildren();
    clearPreview(); el('preview-box').hidden = true;
    el('assignee').replaceChildren();
    for (const button of el('cases').querySelectorAll('[aria-current]')) button.removeAttribute('aria-current');
  }
  function clearPreview() {
    el('excerpt').textContent = ''; el('excerpt').hidden = true;
    el('preview-button').setAttribute('aria-expanded', 'false');
    el('preview-button').textContent = 'View limited message excerpt'; el('preview-button').disabled = false;
  }
  function clear() {
    session++; page++; api = undefined; canModerate = false; assignees = [];
    offset = 0; filter = {};
    el('cases').replaceChildren(); resetDetail();
    el('range').textContent = '';
    el('filters').reset();
    el('desk').hidden = true; el('gate').hidden = false;
  }
  function fail(error) {
    if ([401, 403].includes(error?.status)) {
      clear();
      message(error.status === 403 ? 'This account does not have permission for this workspace or action. Sign out to switch accounts.' : 'Your session expired. Sign out and sign in again.');
    } else {
      message('The request did not complete. Refresh to check the current case before retrying.');
    }
  }
  function date(value) {
    const d = new Date(value);
    return value && Number.isFinite(d.valueOf()) ? d.toLocaleString() : 'Not available';
  }
  function fact(label, value) {
    if (value === undefined || value === null || value === '') return;
    const dt = doc.createElement('dt'), dd = doc.createElement('dd');
    dt.textContent = label; dd.textContent = String(value);
    el('facts').append(dt, dd);
  }
  function renderActions(data) {
    const statuses = NEXT[data.status] || [];
    const editable = canModerate && statuses.length > 0;
    el('action-form').hidden = !editable;
    if (!editable) return;
    const ids = Array.from(new Set([...assignees, ...(data.assignee ? [data.assignee] : [])]));
    el('assignee').replaceChildren(option('', 'Unassigned'), ...ids.map(id => option(id, id)));
    el('assignee').value = data.assignee || '';
    options('action-status', Object.fromEntries(statuses.map(s => [s, STATUS[s]])));
    el('action-status').value = data.status;
    options('decision-reason', DECISION, 'Select a reason');
    refreshDisposition();
    el('save').disabled = false;
  }
  function refreshDisposition() {
    const status = el('action-status').value;
    const needed = status === 'resolved';
    const previous = el('decision-reason').value;
    const decisions = Object.entries(DECISION).filter(([key]) =>
      status === selected?.status || !['resolved', 'escalated'].includes(status) || !['triage', 'assignment'].includes(key));
    options('decision-reason', Object.fromEntries(decisions), 'Select a reason');
    if (decisions.some(([key]) => key === previous)) el('decision-reason').value = previous;
    options('disposition', needed ? {noAction: DISPOSITION.noAction, contentAction: DISPOSITION.contentAction, userAction: DISPOSITION.userAction} : {}, status === 'escalated' ? 'Escalate' : needed ? 'Select a disposition' : 'Not applicable');
    el('disposition').disabled = !needed; el('disposition').required = needed;
    el('action-hint').textContent = selected?.source === 'coach'
      ? 'Recording a decision does not notify the model team. Follow the Coach escalation procedure.'
      : 'Recording a decision does not remove content or suspend members. Follow the community moderation procedure.';
  }
  function renderDetail(data, focus) {
    selected = data;
    el('detail-hint').textContent = canModerate ? 'Only the fields needed for triage are shown.' : 'Read-only access. Only the fields needed for triage are shown.';
    el('facts').replaceChildren();
    fact('Reference', data.id); fact('Source', SOURCE[data.source] ?? describe(data.source));
    fact('Target', describe(data.targetType)); fact('Reported item ID', data.targetId);
    fact('Group reference', data.groupId); fact('Report reason', describe(data.reason));
    fact('Filed', date(data.createdAtUtc));
    if (data.targetCreatedAtUtc) fact('Item created', date(data.targetCreatedAtUtc));
    if (data.coachPurpose) fact('Coach purpose', describe(data.coachPurpose));
    fact('Status', STATUS[data.status] ?? describe(data.status));
    fact('Assignee', data.assignee || 'Unassigned');
    if (data.disposition) fact('Disposition', DISPOSITION[data.disposition] ?? describe(data.disposition));
    if (data.decisionReason) fact('Decision reason', DECISION[data.decisionReason] ?? describe(data.decisionReason));
    if (data.updatedAtUtc) fact('Last updated', date(data.updatedAtUtc));
    el('case-content').hidden = false;
    for (const button of el('cases').querySelectorAll('button')) {
      if (button.dataset.id === data.id) button.setAttribute('aria-current', 'true');
      else button.removeAttribute('aria-current');
    }
    clearPreview(); el('preview-box').hidden = !(canModerate && data.targetType === 'groupMessage');
    renderActions(data);
    if (focus) el('detail-title').focus();
  }
  async function show(id, focus = true) {
    resetDetail();
    const ticket = record;
    message('Loading case…');
    try {
      const data = await api.detail(id);
      if (ticket !== record) return;
      renderDetail(data, focus); message('');
    } catch (error) { if (ticket === record) fail(error); }
  }
  function renderQueue(data) {
    const items = data.items, total = data.total;
    el('range').textContent = total && items.length
      ? 'Showing ' + (offset + 1) + '–' + (offset + items.length) + ' of ' + total
      : 'No reports match these filters.';
    for (const item of items) {
      const li = doc.createElement('li'), button = doc.createElement('button'), meta = doc.createElement('span');
      button.type = 'button'; button.className = 'case-button'; button.dataset.id = item.id;
      button.textContent = (SOURCE[item.source] ?? describe(item.source)) + ' · ' + describe(item.targetType);
      meta.className = 'case-meta'; meta.textContent = [STATUS[item.status] ?? describe(item.status), date(item.createdAtUtc), item.id].join(' · ');
      button.append(meta); button.addEventListener('click', () => show(item.id));
      li.append(button); el('cases').append(li);
    }
    el('prev').disabled = offset === 0;
    el('next').disabled = offset + PAGE_SIZE >= total || offset + PAGE_SIZE > 10000;
  }
  async function loadQueue(keepId, done = '') {
    const ticket = ++page;
    resetDetail(); el('cases').replaceChildren(); el('range').textContent = 'Loading reports…';
    el('prev').disabled = el('next').disabled = true;
    message('');
    try {
      const result = await api.list(filter, offset);
      if (ticket !== page) return;
      if (offset >= result.total && offset > 0) {
        offset = Math.max(0, (Math.ceil(result.total / PAGE_SIZE) - 1) * PAGE_SIZE);
        return loadQueue(keepId, done);
      }
      renderQueue(result); el('desk').hidden = false; el('gate').hidden = true;
      if (keepId && result.items.some(row => row.id === keepId)) await show(keepId, false);
      if (ticket === page && done) message(done);
    } catch (error) {
      if (ticket !== page) return;
      el('range').textContent = 'Queue unavailable.';
      fail(error);
    }
  }
  options('source', SOURCE, 'All sources'); options('filter-status', STATUS, 'All statuses');
  el('sign-in').addEventListener('click', async () => {
    el('sign-in').disabled = true;
    const ticket = ++session;
    message('Checking access…');
    try {
      const getToken = await login.signIn();
      if (ticket !== session) return;
      el('sign-out').hidden = false;
      api = makeApi(getToken);
      const permissions = await api.permissions();
      if (ticket !== session) return;
      canModerate = permissions.canModerate === true;
      if (canModerate) {
        const data = await api.assignees();
        if (ticket !== session) return;
        assignees = data.items.map(row => row.id);
      }
      await loadQueue();
    } catch (error) {
      if (ticket !== session) return;
      if (error instanceof ApiError) fail(error);
      else message('Could not open the workspace. Sign in again or contact your workspace administrator.');
      el('sign-in').disabled = !el('sign-out').hidden;
    }
  });
  el('sign-out').addEventListener('click', async () => {
    clear(); message('Signing out…');
    el('sign-in').disabled = true; el('sign-out').disabled = true;
    try {
      await login.signOut();
      el('sign-out').hidden = true; el('sign-in').disabled = false; message('Signed out.');
    } catch {
      message('Sign-out did not finish. Close this tab to end the in-memory session.');
    } finally { el('sign-out').disabled = false; }
  });
  el('filters').addEventListener('submit', e => {
    e.preventDefault(); filter = {source: el('source').value, status: el('filter-status').value, assignee: el('filter-assignee').value};
    offset = 0; loadQueue();
  });
  el('filters').addEventListener('reset', () => {
    if (!api) return;
    filter = {}; offset = 0; loadQueue();
  });
  el('prev').addEventListener('click', () => { offset -= PAGE_SIZE; loadQueue(); });
  el('next').addEventListener('click', () => { offset += PAGE_SIZE; loadQueue(); });
  el('reload').addEventListener('click', () => loadQueue(selected?.id));
  el('preview-button').addEventListener('click', async () => {
    if (!api || !canModerate || selected?.targetType !== 'groupMessage') return;
    if (!el('excerpt').hidden) { clearPreview(); return; }
    const ticket = record;
    el('preview-button').disabled = true; message('Loading excerpt…');
    try {
      const data = await api.preview(selected.id);
      if (ticket !== record) return;
      el('excerpt').textContent = data.excerpt + (data.truncated ? ' …' : '');
      el('excerpt').hidden = false;
      el('preview-button').setAttribute('aria-expanded','true');
      el('preview-button').textContent = 'Hide excerpt'; message('');
    } catch (error) {
      if (ticket !== record) return;
      if (error?.status === 404) message('This message excerpt is no longer available.');
      else fail(error);
    } finally { if (ticket === record) el('preview-button').disabled = false; }
  });
  el('action-status').addEventListener('change', refreshDisposition);
  el('action-form').addEventListener('submit', async e => {
    e.preventDefault();
    if (!api || !canModerate || !selected || el('save').disabled) return;
    let patch;
    try {
      patch = casePatch(selected, {status: el('action-status').value, assignee: el('assignee').value,
        disposition: el('disposition').value, decisionReason: el('decision-reason').value});
    } catch (error) { message(error.message); return; }
    const ticket = record, id = selected.id;
    el('save').disabled = true; message('Saving case…');
    try {
      await api.update(id, patch);
      if (ticket === record) await loadQueue(id, 'Case updated.');
    } catch (error) {
      if (ticket !== record) return;
      if (error?.status === 409) {
        await show(id, false);
        if (selected?.id === id) message('Another moderator updated this case. Check the latest values before saving.');
      } else if (error?.status === 400) {
        message('This update is not valid for the current case. Check the assignee, status, disposition and decision reason.');
      } else if (error?.status === 404) {
        await loadQueue(undefined, 'This case is no longer available.');
      } else fail(error);
    } finally { if (ticket === record) el('save').disabled = false; }
  });
  return {
    clear,
    ready(auth) { login = auth; el('sign-in').disabled = false; message(''); },
    unavailable() { el('sign-in').disabled = true; message('Staff sign-in is unavailable. Contact your workspace administrator.'); },
  };
}
