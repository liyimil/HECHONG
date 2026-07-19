import http from 'k6/http';
import { check } from 'k6';
import exec from 'k6/execution';

const baseUrl = __ENV.BASE_URL;
const householdId = __ENV.HOUSEHOLD_ID;
const token = __ENV.ACCESS_TOKEN;
const taskInputs = JSON.parse(__ENV.TASK_INPUTS_JSON || '[]');

export const options = {
  scenarios: {
    today: {
      executor: 'constant-arrival-rate',
      exec: 'readToday',
      rate: Number(__ENV.TODAY_RATE || 10),
      timeUnit: '1s',
      duration: __ENV.DURATION || '2m',
      preAllocatedVUs: 10,
      maxVUs: 50,
    },
    ...(taskInputs.length > 0
      ? {
          complete: {
            executor: 'shared-iterations',
            exec: 'completeTasks',
            vus: Math.min(taskInputs.length, 20),
            iterations: taskInputs.length,
            maxDuration: '2m',
          },
        }
      : {}),
  },
  thresholds: {
    'http_req_duration{name:today}': ['p(95)<2000'],
    'http_req_duration{name:complete}': ['p(95)<1000'],
    http_req_failed: ['rate<0.01'],
  },
};

const headers = {
  authorization: `Bearer ${token}`,
  'content-type': 'application/json',
};

export function readToday() {
  const response = http.get(
    `${baseUrl}/v1/households/${householdId}/today?timezone=Asia%2FShanghai`,
    { headers, tags: { name: 'today' } },
  );
  check(response, { 'today is 200': (value) => value.status === 200 });
}

export function completeTasks() {
  const input = taskInputs[exec.scenario.iterationInTest];
  const response = http.post(
    `${baseUrl}/v1/households/${householdId}/care-tasks/${input.id}/complete`,
    JSON.stringify({
      requestId: uuid(),
      expectedVersion: input.version,
      performedAt: new Date().toISOString(),
      source: 'APP',
    }),
    { headers, tags: { name: 'complete' } },
  );
  check(response, { 'complete is 200': (value) => value.status === 200 });
}

function uuid() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (value) => {
    const random = Math.floor(Math.random() * 16);
    const next = value === 'x' ? random : (random & 0x3) | 0x8;
    return next.toString(16);
  });
}
