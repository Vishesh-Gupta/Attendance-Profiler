// Local emulators only: fills the app with a large, deliberately awkward dataset so every screen
// can be seen full. Long and non-Latin names, many events, teams, scores and published results.
//   npm run emulators        (in one terminal)
//   npm run seed             (in another), then sign in with any account below, password "password123"
import { createRequire } from 'node:module';

// The admin SDK is installed for the Cloud Functions (npm install in firebase/functions), so load it from there.
const require = createRequire(new URL('./functions/', import.meta.url));
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
initializeApp({ projectId: 'demo-attendance' });
const db = getFirestore();
const auth = getAuth();

const PASSWORD = 'password123';
const DAY = 86_400_000;
const today = Math.floor(Date.now() / DAY);
const at = (epochDay, hour = 10) => Timestamp.fromMillis(epochDay * DAY + hour * 3_600_000);

// The same data every run.
let seed = 20261227;
const random = () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const pick = (list) => list[Math.floor(random() * list.length)];
const sample = (list, count) => [...list].sort(() => random() - 0.5).slice(0, count);

const LONG_ORG = 'Massachusetts Institute of Technology, Department of Electrical Engineering and Computer Science';
const orgs = ['University of Waterloo', 'University of Toronto', 'McGill', 'UBC', 'Shopify', '', LONG_ORG, 'Wilfrid Laurier University'];

const staff = [
  ['organizer', 'Olivia Organizer', 'ORGANIZER', 'Hack the North'],
  ['judge', 'Jamal Judge', 'JUDGE', 'Shopify'],
  ['judge2', 'Dr. Priyanka Venkataraghavan-Subramaniam', 'JUDGE', LONG_ORG],
  ['judge3', '김민준', 'JUDGE', 'Samsung'],
  ['volunteer', 'Vera Volunteer', 'VOLUNTEER', 'University of Waterloo'],
  ['volunteer2', 'Bartholomew Featherstonehaugh-Cholmondeley', 'VOLUNTEER', ''],
];
const participantNames = [
  'Ada Lovelace',
  'Wolfeschlegelsteinhausenbergerdorff Maximilian-Alexander von Hohenzollern-Sigmaringen III',
  'Li', 'José Ángel Ñandú-Müller', '张伟', 'محمد علي الحسيني', "Siobhán O'Brien-Smith", 'X Æ A-Xii', 'Sam 🚀 Rivera',
  'grace hopper', 'ALAN TURING', 'Nguyễn Thị Minh Khai', 'Zoë Saldaña-Pérez', 'Thandiwe Nkosi', 'Øyvind Bjørnson',
  'Katherine Johnson', 'Linus Torvalds', 'Margaret Hamilton', 'Dennis Ritchie', 'Barbara Liskov', 'Tim Berners-Lee',
  'Radia Perlman', 'Ken Thompson', 'Hedy Lamarr', 'Guido van Rossum', 'Frances Allen', 'Donald Knuth', 'Annie Easley',
  'Bjarne Stroustrup', 'Shafi Goldwasser', 'Yukihiro Matsumoto', 'Fei-Fei Li', 'Brendan Eich', 'Joan Clarke',
  'James Gosling', 'Mary Jackson', 'Vint Cerf', 'Sophie Wilson', 'Edsger Dijkstra', 'Karen Spärck Jones',
  'Anders Hejlsberg', 'Dorothy Vaughan',
];

const users = [
  ...staff.map(([id, name, role, organization]) => ({ uid: id, email: `${id}@demo.test`, name, role, organization })),
  ...participantNames.map((name, i) => ({
    uid: i === 0 ? 'ada' : i === 1 ? 'longname' : `p${i}`,
    email: i === 0 ? 'ada@demo.test' : i === 1 ? 'longname@demo.test' : `p${i}@demo.test`,
    name,
    role: 'PARTICIPANT',
    organization: i === 1 ? LONG_ORG : pick(orgs),
  })),
];
const participants = users.filter((u) => u.role === 'PARTICIPANT');
const byUid = Object.fromEntries(users.map((u) => [u.uid, u]));

const LONG_TEXT =
  'A 36-hour hackathon bringing together a thousand students from around the world to build something ' +
  'they are proud of. Meals, hardware, mentors and workshops are provided throughout the weekend. Bring a ' +
  'laptop, a charger, government ID and a sleeping bag if you plan to stay overnight. Doors open at 6pm on ' +
  'the first day and judging starts at 10am on the last.';

const events = [
  { id: 'past1', name: 'Hack the North 2025', location: 'Waterloo, ON', start: -400, end: -398 },
  { id: 'past2', name: 'Winter Build Night', location: 'Toronto, ON', start: -300, end: -300 },
  { id: 'past3', name: 'Spring Hardware Jam', location: '', start: -200, end: -199 },
  { id: 'past4', name: 'Summer of Code Showcase and Community Demo Day for First-Time Hackers', location: 'Montréal, QC', start: -120, end: -119 },
  { id: 'past5', name: 'Data Dive', location: 'Online', start: -60, end: -60 },
  { id: 'past6', name: 'Autumn Hack Weekend', location: 'Vancouver, BC', start: -20, end: -19, description: LONG_TEXT },
  { id: 'now', name: 'Hack the North 2026', location: 'Engineering 7, University of Waterloo', start: 0, end: 2, description: LONG_TEXT },
  { id: 'soon', name: 'Design Sprint', location: 'Kitchener, ON', start: 10, end: 10 },
  { id: 'next', name: 'New Year Hackathon', location: 'Ottawa, ON', start: 30, end: 31, description: 'Start the year by building something.' },
  { id: 'month', name: 'February Build Month', location: 'Online', start: 40, end: 70 },
  {
    id: 'long',
    name: 'International Collegiate Hackathon for Sustainable Urban Mobility and Climate Resilience 2027 (Winter Edition)',
    location: 'Sir John A. Macdonald Building, Room 1404-B, 144 Wellington Street, Ottawa, Ontario, Canada',
    start: 75, end: 77, description: LONG_TEXT + ' ' + LONG_TEXT,
  },
  { id: 'far', name: 'Hack the North 2027', location: 'Waterloo, ON', start: 260, end: 262 },
  { id: 'bare', name: 'TBD', location: '', start: 120, end: 120 },
];

const writer = db.bulkWriter();
const set = (path, data) => writer.set(db.doc(path), data);

for (const u of users) {
  await auth.createUser({ uid: u.uid, email: u.email, password: PASSWORD }).catch((e) => {
    if (e.code !== 'auth/uid-already-exists' && e.code !== 'auth/email-already-exists') throw e;
  });
  set(`users/${u.uid}`, { name: u.name, email: u.email, organization: u.organization, role: u.role, createdAt: at(today - 500) });
}

for (const e of events) {
  set(`events/${e.id}`, {
    name: e.name, location: e.location, description: e.description ?? '',
    startEpochDay: today + e.start, endEpochDay: today + e.end, createdBy: 'organizer', createdAt: at(today - 500),
  });
}

const register = (eventId, uid, status, day) =>
  set(`events/${eventId}/registrations/${uid}`, { userId: uid, status, registeredAt: at(day, 9 + Math.floor(random() * 9)) });
const checkIn = (eventId, uid, day) =>
  set(`events/${eventId}/checkIns/${uid}`, {
    userId: uid, checkedInAt: at(day, 8 + Math.floor(random() * 6)), checkedInBy: pick(['volunteer', 'volunteer2', 'organizer']),
    method: random() < 0.8 ? 'QR' : 'MANUAL',
  });

const titles = [
  'Pocket Robot', 'GreenRoute', 'StudyBuddy AI', 'Sign Language Translator Glove with Real-Time Haptic Feedback and Offline Speech Synthesis',
  'Pantry', 'Open Transit Map', 'Bee Counter', 'Q', 'Accessible Campus Wayfinding', 'Laundry Ping', 'CodeReview Coach',
];
const scoreFor = () => 4 + Math.floor(random() * 7);
/** Creates teams for [eventId] from [pool]. Returns the projects, with averages where judges have scored. */
function makeTeams(eventId, pool, count, scoredShare) {
  const free = [...pool];
  const projects = [];
  for (let i = 0; i < count && free.length > 0; i++) {
    const size = i === 0 ? Math.min(4, free.length) : 1 + Math.floor(random() * Math.min(4, free.length));
    const members = free.splice(0, size);
    const id = `${eventId.toUpperCase()}-TEAM${i + 1}`;
    const judges = sample(['judge', 'judge2', 'judge3'], 1 + Math.floor(random() * 3));
    if (i < 3 && !judges.includes('judge')) judges.push('judge');
    set(`events/${eventId}/projects/${id}`, {
      title: titles[i % titles.length],
      description: i % 3 === 0 ? LONG_TEXT : 'Built over the weekend with a lot of coffee.',
      link: i % 2 === 0 ? `https://github.com/example/${titles[i % titles.length].toLowerCase().replace(/\W+/g, '-')}` : '',
      memberIds: members.map((m) => m.uid),
      members: Object.fromEntries(members.map((m) => [m.uid, m.name])),
      createdBy: members[0].uid, assignedJudges: judges, createdAt: at(today - 30), updatedAt: at(today - 1),
    });
    for (const m of members) set(`events/${eventId}/teamMembers/${m.uid}`, { projectId: id });
    const totals = [];
    for (const judgeId of judges) {
      if (random() > scoredShare) continue;
      const s = { innovation: scoreFor(), technical: scoreFor(), design: scoreFor(), impact: scoreFor() };
      totals.push(s.innovation + s.technical + s.design + s.impact);
      set(`events/${eventId}/projects/${id}/scores/${judgeId}`, {
        judgeId, ...s,
        comment: i % 2 === 0 ? 'Strong demo and a clear problem. The onboarding could be simpler, and I would like to see real user testing next.' : '',
        updatedAt: at(today - 1),
      });
    }
    projects.push({
      id, title: titles[i % titles.length], members: members.map((m) => m.name),
      average: totals.length ? totals.reduce((a, b) => a + b, 0) / totals.length : null, judgeCount: totals.length,
    });
  }
  return projects;
}

const ada = byUid.ada;
const others = participants.filter((p) => p.uid !== 'ada');

// Past events: most confirmed people came, a few didn't. Ada went to nearly all of them.
for (const e of events.filter((x) => x.end < 0)) {
  const day = today + e.start;
  const going = sample(others, 12 + Math.floor(random() * 18));
  for (const p of going) {
    register(e.id, p.uid, 'CONFIRMED', day - 40);
    if (random() < 0.82) checkIn(e.id, p.uid, day);
  }
  register(e.id, 'ada', 'CONFIRMED', day - 40);
  if (e.id !== 'past3') checkIn(e.id, 'ada', day);
  for (const s of sample(staff, 3)) checkIn(e.id, s[0], day);
  if (e.id === 'past6' || e.id === 'past5') {
    const ranked = makeTeams(e.id, [ada, ...going.slice(0, 16)], 7, 1)
      .sort((a, b) => (b.average ?? -1) - (a.average ?? -1))
      .map((p, i) => ({ projectId: p.id, title: p.title, members: p.members, rank: p.average == null ? null : i + 1, average: p.average, judgeCount: p.judgeCount }));
    set(`events/${e.id}/results/leaderboard`, { entries: ranked, publishedAt: at(today + e.end + 1), publishedBy: 'organizer' });
  }
}

// Today's event: every status, a busy check-in desk, teams part-way through judging.
const confirmedNow = others.slice(0, 26);
for (const p of confirmedNow) register('now', p.uid, 'CONFIRMED', today - 30);
for (const p of confirmedNow.slice(0, 17)) checkIn('now', p.uid, today);
register('now', 'ada', 'CONFIRMED', today - 30);
others.slice(26, 33).forEach((p) => register('now', p.uid, 'PENDING', today - 3));
others.slice(33, 36).forEach((p) => register('now', p.uid, 'APPROVED', today - 10));
others.slice(36, 39).forEach((p) => register('now', p.uid, 'WAITLISTED', today - 12));
others.slice(39, 41).forEach((p) => register('now', p.uid, 'DECLINED', today - 12));
for (const s of ['judge', 'volunteer', 'organizer']) checkIn('now', s, today);
makeTeams('now', [ada, byUid.longname, ...confirmedNow.slice(1, 22)], 9, 0.6);

// Later events: applications at every stage.
const statuses = ['PENDING', 'PENDING', 'APPROVED', 'CONFIRMED', 'CONFIRMED', 'WAITLISTED', 'DECLINED'];
for (const e of events.filter((x) => x.start > 0)) {
  for (const p of sample(others, e.id === 'bare' ? 0 : 14)) register(e.id, p.uid, pick(statuses), today - 5);
}
register('next', 'ada', 'APPROVED', today - 6);
register('long', 'ada', 'PENDING', today - 2);
register('soon', 'ada', 'WAITLISTED', today - 8);

await writer.close();
console.log(`Seeded ${users.length} accounts and ${events.length} events. Password for every account: ${PASSWORD}`);
console.log('  organizer@demo.test, judge@demo.test, volunteer@demo.test, ada@demo.test (participant), longname@demo.test');
