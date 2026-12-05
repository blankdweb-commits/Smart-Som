// Fixtures for the DEV-only result preview (/rumble?devResult=...) and for the tests.
// Load this file ONLY through a dynamic import inside an import.meta.env.DEV guard,
// so it never reaches the production build. Names are neutral on purpose.
// ASCII-only on purpose (see ArenaResultScreen.jsx).

const DOT = " " + String.fromCharCode(183) + " ";

const me = { name: "Player One", score: 27, answered: 31, correct: 27, wrong: 4 };
const opp = { name: "Player Two", score: 22, answered: 30, correct: 22, wrong: 8 };
const course = { label: "Anatomy", poolSubject: "Anatomy & Physiology", poolSize: 40 };

const win = {
  status: "final",
  outcome: "win",
  me,
  opp,
  course,
  pool: true,
  settlement: { scDelta: 80 },
  rewards: { xp: 25, rankPts: 18 },
  rank: { from: "Silver II", to: "Gold I", points: 62, goal: 100 },
  streak: { current: 3, goal: 5 },
  stats: { avgSeconds: 3.4, fastestSeconds: 1.2, fastestQuestion: 14, bestRun: 9 },
  missedCount: 4,
  rematchNote: "Anatomy" + DOT + "same stake" + DOT + "they get a challenge to accept",
};

const loss = {
  status: "final",
  outcome: "loss",
  me: { name: "Player One", score: 24, answered: 31, correct: 24, wrong: 7 },
  opp: { name: "Player Two", score: 27, answered: 30, correct: 27, wrong: 3 },
  course: { label: "FON", poolSubject: "Foundation of Nursing", poolSize: 40 },
  pool: true,
  settlement: { scDelta: -50 },
  rewards: { xp: 10, rankPts: -8 },
  h2h: { wins: 1, losses: 2 },
  slipped: [
    { topic: "Hand hygiene", correct: 7, total: 8 },
    { topic: "Vital signs", correct: 6, total: 8 },
    { topic: "Medication safety", correct: 2, total: 6 },
    { topic: "Other topics", correct: 9, total: 9 },
  ],
  missed: {
    index: 1,
    total: 7,
    question: "Before giving a medication, which pair of identifiers should the nurse check on the client's armband?",
    picked: "Room number and bed",
    correct: "Full name and date of birth",
    explanation: "Room and bed can change. Two unique identifiers confirm the right client.",
  },
  missedCount: 7,
  rematchNote: "FON" + DOT + "same stake" + DOT + "they get a challenge to accept",
};

const draw = {
  status: "final",
  outcome: "draw",
  me: { name: "Player One", score: 24, answered: 30, correct: 24, wrong: 6 },
  opp: { name: "Player Two", score: 24, answered: 30, correct: 24, wrong: 6 },
  course: { label: "FON" },
  pool: false,
  settlement: { scDelta: 0, refunded: true },
};

const forfeit = {
  status: "final",
  outcome: "forfeit",
  me: { name: "Player One", score: 12, answered: 14, correct: 12, wrong: 2 },
  opp: { name: "Player Two" },
  course: { label: "FON" },
  settlement: { scDelta: 80 },
  rewards: { xp: 15 },
};

const practice = {
  status: "final",
  outcome: "practice",
  me: { name: "Player One", score: 26, answered: 40, correct: 26, wrong: 14 },
  opp: { name: "The House" },
  course: { label: "Anatomy", poolSubject: "Anatomy & Physiology", poolSize: 40 },
  pool: true,
  botName: "House bot",
};

const loading = { status: "loading" };

const unconfirmed = {
  status: "unconfirmed",
  me: { name: "Player One", answered: 31, correct: 27, wrong: 4 },
  course: null,
};

// Only the fields every real result has. Used to prove that optional sections stay hidden.
const winMinimal = {
  status: "final",
  outcome: "win",
  me: { name: "Player One", score: 27 },
  opp: { name: "Player Two", score: 22 },
  course: null,
  pool: false,
};

const lossMinimal = {
  status: "final",
  outcome: "loss",
  me: { name: "Player One", score: 24 },
  opp: { name: "Player Two", score: 27 },
  course: null,
  pool: false,
};

export const RESULT_FIXTURES = {
  loading,
  unconfirmed,
  win,
  loss,
  draw,
  forfeit,
  practice,
  winMinimal,
  lossMinimal,
};

export const DEV_PREVIEW_KEYS = ["loading", "unconfirmed", "win", "loss", "draw", "forfeit", "practice"];
