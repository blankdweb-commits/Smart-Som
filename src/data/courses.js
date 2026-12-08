export const COURSES = ["Pharmacology", "FON", "Medsurg", "Anatomy", "Reproductive Health"];

// Picker label -> 1v1 bank subject (public.blitz_duel_questions.subject).
// This is the label-to-subject source for the picker; it must agree with
// scripts/dev/1v1-bank-manifest.json and the v120 _arena_course_subject
// VALUES (locked by scripts/dev/test-course-subjects.mjs).
export const COURSE_SUBJECTS = {
  "Pharmacology": "Pharmacology",
  "FON": "Foundation of Nursing",
  "Medsurg": "Medical-Surgical Nursing",
  "Anatomy": "Anatomy & Physiology",
  "Reproductive Health": "Reproductive Health and Maternity Nursing",
};

export const COURSE_KEY = "polynurse.1v1.course";

// Maps verified 1v1 pool subject labels (from public.blitz_duel_questions)
// to the corresponding Quiz practice deep-link subject when a player chooses
// to practise a verified weak course after a completed match.
export const PRACTICE_SUBJECT_FOR_COURSE = {
  "Foundation of Nursing": "Fundamentals of Nursing",
  "FON": "Fundamentals of Nursing",
  "Medical-Surgical Nursing": "Medical-Surgical Nursing IV",
  "Medsurg": "Medical-Surgical Nursing IV",
  "Anatomy & Physiology": "Applied Anatomy & Physiology",
  "Anatomy": "Applied Anatomy & Physiology",
  "Reproductive Health and Maternity Nursing": "Reproductive Health",
  "Reproductive Health": "Reproductive Health",
  "Pharmacology": "Pharmacology",
};

export const resolvePracticeSubject = (courseName) => {
  if (!courseName) return null;
  const trimmed = String(courseName).trim();
  return PRACTICE_SUBJECT_FOR_COURSE[trimmed] || null;
};
