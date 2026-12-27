// Local emulators only: makes the account with the given email an organizer.
//   npm run make-organizer -- you@example.com
// Sign up in the app first. On a real project, set the role in the Firebase console instead.
const email = process.argv[2];
if (!email) {
  console.error('Usage: npm run make-organizer -- <email>');
  process.exit(1);
}
const base = 'http://127.0.0.1:8080/v1/projects/demo-attendance/databases/(default)/documents';
const headers = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

const found = await (await fetch(`${base}:runQuery`, {
  method: 'POST',
  headers,
  body: JSON.stringify({
    structuredQuery: {
      from: [{ collectionId: 'users' }],
      where: { fieldFilter: { field: { fieldPath: 'email' }, op: 'EQUAL', value: { stringValue: email } } },
    },
  }),
})).json();
const name = found[0]?.document?.name;
if (!name) {
  console.error(`No account with the email ${email}. Sign up in the app first, with the emulators running.`);
  process.exit(1);
}
const res = await fetch(`http://127.0.0.1:8080/v1/${name}?updateMask.fieldPaths=role`, {
  method: 'PATCH',
  headers,
  body: JSON.stringify({ fields: { role: { stringValue: 'ORGANIZER' } } }),
});
if (!res.ok) {
  console.error(`Failed: ${res.status} ${await res.text()}`);
  process.exit(1);
}
console.log(`${email} is now an organizer.`);
