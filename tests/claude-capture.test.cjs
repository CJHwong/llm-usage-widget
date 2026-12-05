const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { test } = require('node:test');

const source = readFileSync('LLMUsageWidget/App/Sources/App/Scraper.swift', 'utf8');
const script = source.match(/private static let claudeCaptureScript = """\n([\s\S]*?)\n    """/)[1];
const captureUsage = eval(`(${script})`);

const usageBody = { seven_day: { utilization: 100 } };

function browserPage({ org = 'org-1', status = 200, invalidJSON = false, requestFails = false } = {}) {
  const requested = [];
  const cookies = org ? [{ name: 'lastActiveOrg', value: org }] : [];
  const request = {
    async get(url) {
      requested.push(url);
      if (requestFails) throw new Error('Request timed out');
      return {
        status: () => status,
        async json() {
          if (invalidJSON) throw new Error('Invalid JSON');
          return usageBody;
        },
      };
    },
  };
  return {
    context: () => ({ async cookies() { return cookies; }, request }),
    requested,
  };
}

async function captureResult(options) {
  const page = browserPage(options);
  const result = JSON.parse(await captureUsage(page));
  return { result, requested: page.requested };
}

test('requests only the usage endpoint of the active organization', async () => {
  const { result, requested } = await captureResult();
  assert.deepEqual(result, { usage: usageBody });
  assert.deepEqual(requested, ['https://claude.ai/api/organizations/org-1/usage']);
});

test('reports an HTTP failure from the usage endpoint', async () => {
  const { result } = await captureResult({ status: 403 });
  assert.deepEqual(result, { issue: 'Claude usage returned HTTP 403' });
});

test('reports a response that is not JSON', async () => {
  const { result } = await captureResult({ invalidJSON: true });
  assert.deepEqual(result, { issue: 'Claude usage response was not JSON' });
});

test('reports a failed request', async () => {
  const { result } = await captureResult({ requestFails: true });
  assert.deepEqual(result, { issue: 'Claude usage request failed' });
});

test('reports a missing organization without sending a request', async () => {
  const { result, requested } = await captureResult({ org: null });
  assert.deepEqual(result, { issue: 'No active Claude organization' });
  assert.deepEqual(requested, []);
});
