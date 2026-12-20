// Обмен GitHub OIDC на короткоживущий IAM-токен сервисного аккаунта YC.
import { appendFileSync } from 'node:fs';

const env = process.env;
for (const name of ['YC_SA_ID', 'ACTIONS_ID_TOKEN_REQUEST_URL', 'ACTIONS_ID_TOKEN_REQUEST_TOKEN', 'GITHUB_ENV']) {
  if (!env[name]) throw new Error(`Missing ${name}`);
}

async function request(url, options) {
  const response = await fetch(url, { ...options, redirect: 'error', signal: AbortSignal.timeout(15000) });
  if (!response.ok) throw new Error(`Token exchange: HTTP ${response.status} at ${new URL(url).hostname}`);
  return response.json();
}

const oidc = await request(env.ACTIONS_ID_TOKEN_REQUEST_URL, {
  headers: { Authorization: `Bearer ${env.ACTIONS_ID_TOKEN_REQUEST_TOKEN}` },
});
if (!oidc.value) throw new Error('Empty GitHub OIDC token');

const iam = await request('https://auth.yandex.cloud/oauth/token', {
  method: 'POST',
  body: new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:token-exchange',
    requested_token_type: 'urn:ietf:params:oauth:token-type:access_token',
    audience: env.YC_SA_ID,
    subject_token: oidc.value,
    subject_token_type: 'urn:ietf:params:oauth:token-type:id_token',
  }),
});
const token = iam.access_token;
if (typeof token !== 'string' || !token || /[\r\n]/.test(token)) throw new Error('Invalid IAM token');
console.log(`::add-mask::${token}`);
appendFileSync(env.GITHUB_ENV, `YC_TOKEN=${token}\n`);
