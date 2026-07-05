// Load smoke test for Thrive-AI (Phase 7) — run manually, not in CI by default.
//
// Exercises the two hot paths: GET /health (cheap, unauthenticated) and
// POST /chat (the expensive, model-grounded turn). Documents an expected p95.
//
// Prereqs: install k6 (https://k6.io) and run the backend locally.
//
//   # 1. get a token
//   TOKEN=$(curl -s -X POST localhost:8000/auth/login \
//     -H 'content-type: application/json' \
//     -d '{"email":"you@example.com","password":"Passw0rd123"}' | jq -r .access_token)
//   # 2. run the smoke test
//   k6 run -e BASE_URL=http://localhost:8000 -e TOKEN=$TOKEN backend/scripts/load_smoke.js
//
// Expected (single-worker dev box, LLM fallback path): /health p95 < 50ms,
// /chat p95 < 800ms. Tune thresholds to your target hardware.

import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8000';
const TOKEN = __ENV.TOKEN || '';

export const options = {
  scenarios: {
    health: {
      executor: 'constant-vus',
      vus: 10,
      duration: '30s',
      exec: 'health',
    },
    chat: {
      executor: 'constant-vus',
      vus: 5,
      duration: '30s',
      exec: 'chat',
      startTime: '0s',
    },
  },
  thresholds: {
    'http_req_duration{scenario:health}': ['p(95)<50'],
    'http_req_duration{scenario:chat}': ['p(95)<800'],
    http_req_failed: ['rate<0.01'],
  },
};

export function health() {
  const res = http.get(`${BASE_URL}/health`);
  check(res, { 'health 200': (r) => r.status === 200 });
  sleep(1);
}

export function chat() {
  const res = http.post(
    `${BASE_URL}/chat`,
    JSON.stringify({ message: 'How am I doing today?' }),
    {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${TOKEN}`,
      },
    },
  );
  check(res, { 'chat 200': (r) => r.status === 200 });
  sleep(1);
}
