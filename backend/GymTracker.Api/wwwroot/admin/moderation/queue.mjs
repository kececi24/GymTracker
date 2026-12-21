// Plain, dependency-free contract shared by the panel and its tests.
export const SOURCE = {ugc: 'Community', coach: 'AI Coach'};
export const STATUS = {open: 'Open', inReview: 'In review', resolved: 'Resolved', escalated: 'Escalated'};
export const DISPOSITION = {noAction: 'No action', contentAction: 'Content action', userAction: 'User action', escalate: 'Escalate'};
export const DECISION = {triage: 'Triage', assignment: 'Assignment', policyViolation: 'Policy violation', noViolation: 'No violation', duplicate: 'Duplicate', insufficientEvidence: 'Insufficient evidence', safetyEscalation: 'Safety escalation', other: 'Other'};
export const NEXT = {open: ['open', 'inReview'], inReview: ['inReview', 'resolved', 'escalated'], escalated: ['escalated', 'inReview'], resolved: []};
export const PAGE_SIZE = 20;
const RESOURCE = '/api/admin/moderation';
const own = (obj, key) => Object.hasOwn(obj, key);

export function describe(value) {
  if (value === null || value === undefined || value === '') return 'Not provided';
  return String(value).replace(/([a-z])([A-Z])/g, '$1 $2').replace(/^./, c => c.toUpperCase());
}

export function casePatch(current, values) {
  if (!NEXT[current.status]?.includes(values.status)) throw new Error('Choose a valid next status.');
  if (!own(DECISION, values.decisionReason)) throw new Error('Choose why you are updating this case.');
  if (values.status !== current.status && ['resolved', 'escalated'].includes(values.status) && ['triage', 'assignment'].includes(values.decisionReason))
    throw new Error('Choose a decision reason for the outcome, not triage or assignment.');
  const patch = {version: current.version, decisionReason: values.decisionReason};
  const assigned = values.assignee || null;
  if (assigned !== (current.assignee || null)) {
    if (assigned) patch.assignee = assigned;
    else patch.unassign = true;
  }
  if (values.status !== current.status) {
    patch.status = values.status;
    if (values.status === 'resolved') {
      if (!own(DISPOSITION, values.disposition) || values.disposition === 'escalate')
        throw new Error('Choose a resolution disposition.');
      patch.disposition = values.disposition;
    } else if (values.status === 'escalated') {
      patch.disposition = 'escalate';
    }
  }
  if (Object.keys(patch).length === 2) throw new Error('Change the status or assignee before saving.');
  return patch;
}

export class ApiError extends Error {
  constructor(status) { super('Moderation request failed.'); this.status = status; }
}

export function staffApi(getToken, fetcher = fetch) {
  async function request(path, options = {}) {
    const token = await getToken();
    if (!token) throw new ApiError(401);
    const headers = {Accept: 'application/json', Authorization: 'Bearer ' + token};
    if (options.body !== undefined) headers['Content-Type'] = 'application/json';
    const response = await fetcher(RESOURCE + path, {
      ...options, headers, cache: 'no-store', credentials: 'omit', redirect: 'error',
    });
    if (!response.ok) throw new ApiError(response.status);
    return response.json();
  }
  const item = id => '/reports/' + encodeURIComponent(id);
  return {
    permissions: () => request('/permissions'),
    assignees: () => request('/assignees'),
    list: ({source = '', status = '', assignee = ''}, offset = 0) => {
      const q = new URLSearchParams({limit: String(PAGE_SIZE), offset: String(offset)});
      if (source) q.set('source', source);
      if (status) q.set('status', status);
      if (assignee.trim()) q.set('assignee', assignee.trim());
      return request('/reports?' + q);
    },
    detail: id => request(item(id)),
    preview: id => request(item(id) + '/preview'),
    update: (id, values) => request(item(id), {method: 'PATCH', body: JSON.stringify(values)}),
  };
}
