import { readFile } from 'node:fs/promises';
import { emitKeypressEvents } from 'node:readline';

const marker = 'submission-v1';
const users = [
  ['9900001', 'admin', 'NUR AISYAH RAHMAN'],
  ['9900002', 'fresh', 'TAN JIA EN'],
  ['9900003', 'active', 'MUHAMMAD HAZIQ AZMAN'],
  ['9900004', 'collector', 'CRAEMY SENG GUI NEA', 'creamy@example.com'],
  ['9900005', 'suspended', 'PRIYA SURESH'],
  ['9900006', 'appeals', 'GOH JUN WEI'],
];

function readSecret(label) {
  const { stdin, stderr } = process;
  if (!stdin.isTTY || !stderr.isTTY) {
    throw new Error('Run the helper in the Terminal tab to enter credentials, or supply the QA environment variables.');
  }

  emitKeypressEvents(stdin);
  const wasRaw = stdin.isRaw;
  stdin.setRawMode(true);
  const characters = [];

  return new Promise((resolve, reject) => {
    function onKeypress(character, key) {
      const cancelled = key.ctrl && (key.name === 'c' || key.name === 'd');
      if (cancelled || key.name === 'return' || key.name === 'enter') {
        stdin.off('keypress', onKeypress);
        stdin.setRawMode(wasRaw);
        stdin.pause();
        stderr.write('\n');
        if (cancelled) reject(new Error('Cancelled.'));
        else resolve(characters.join(''));
      } else if (key.name === 'backspace' && characters.length > 0) {
        characters.pop();
        stderr.write('\b \b');
      } else if (character && !key.ctrl && !key.meta && !/[\u0000-\u001f\u007f]/u.test(character)) {
        for (const symbol of character) {
          characters.push(symbol);
          stderr.write('•');
        }
      }
    }
    stdin.on('keypress', onKeypress);
    stderr.write(`${label}: `);
    stdin.resume();
  });
}

async function main() {
  const args = process.argv.slice(2);
  if (args.length > 1 || (args.length === 1 && args[0] !== '--collector')) {
    throw new Error('Usage: node supabase/testing/create-users.mjs [--collector]');
  }
  const selectedUsers = args.length ? users.filter(([, handle]) => handle === 'collector') : users;
  const { SUPABASE_URL } = JSON.parse(
    await readFile(new URL('../../config/supabase.json', import.meta.url), 'utf8'),
  );
  const project = new URL(SUPABASE_URL);
  if (project.protocol !== 'https:' || !/^[a-z0-9]+\.supabase\.co$/.test(project.hostname)) {
    throw new Error('Use the hosted Supabase project URL in config/supabase.json.');
  }
  const key = (process.env.FASHILITTY_QA_SUPABASE_KEY ?? await readSecret('Supabase secret key')).trim();
  if (!key.startsWith('sb_secret_')) throw new Error('Enter a Supabase key that starts with sb_secret_.');
  const password = process.env.FASHILITTY_QA_PASSWORD ?? await readSecret('Password for the QA accounts');
  if (password.length < 12) throw new Error('Choose a test password with at least 12 characters.');

  async function authRequest(path, body) {
    const response = await fetch(new URL(`/auth/v1/admin/users${path}`, project), {
      method: body ? 'POST' : 'GET',
      headers: { apikey: key, 'Content-Type': 'application/json' },
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(15000),
      redirect: 'error',
    });
    const result = await response.json();
    if (!response.ok) {
      throw new Error(`Auth request failed (${response.status}): ${result.msg ?? result.message ?? 'Check Auth logs.'}`);
    }
    return result;
  }

  const existing = new Map();
  for (let page = 1; ; page++) {
    const { users: entries } = await authRequest(`?page=${page}&per_page=100`);
    for (const user of entries) existing.set(user.email?.toLowerCase(), user);
    if (entries.length < 100) break;
  }

  for (const [id, handle, fullName, address] of selectedUsers) {
    const email = address ?? `fashilitty.qa.${handle}@example.com`;
    const account = existing.get(email);
    if (account) {
      if (account.app_metadata?.fashilitty_qa !== marker || account.user_metadata?.institutional_id !== id) {
        throw new Error(`Account collision for ${email}. Existing account was left untouched.`);
      }
      console.log(`Kept ${email}`);
      continue;
    }
    await authRequest('', {
      email,
      password,
      email_confirm: true,
      user_metadata: { institutional_id: id, full_name: fullName },
      app_metadata: { fashilitty_qa: marker },
    });
    console.log(`Created ${email}`);
  }
  console.log(args.length
    ? 'Run seed-reports.sql with collector_only set to true in the SQL Editor for this same project.'
    : 'Run seed-reports.sql in the SQL Editor for this same project.');
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
