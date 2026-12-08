// Pure course-picker options (AF2). No React, no network, no arena_courses()
// call: v121 is not on LIVE, so the static list in src/data/courses.js is the
// source for now (arena_courses() is a later option once v121 ships).
//
// Lock: COMING_SOON_LABELS must equal the "pending" entries in
// scripts/dev/1v1-bank-manifest.json (asserted by
// scripts/dev/test-course-subjects.mjs), so flipping a bank to "ready" in the
// manifest without flipping this constant fails the test suite.

import { COURSES, COURSE_SUBJECTS } from "../data/courses.js";

export const COMING_SOON_LABELS = ["Pharmacology"];

const norm = (value) => (typeof value === "string" ? value.trim().toLowerCase() : "");

export function courseOptions({ comingSoon = COMING_SOON_LABELS } = {}) {
  const soon = new Set((comingSoon || []).map(norm));
  return COURSES.map((label) => {
    const isSoon = soon.has(norm(label));
    return {
      label,
      subject: COURSE_SUBJECTS[label] ?? null,
      selectable: !isSoon,
      note: isSoon ? "Coming soon" : null,
    };
  });
}

function findOption(options, value) {
  const key = norm(value);
  if (!key || !Array.isArray(options)) return null;
  return options.find((o) => norm(o.label) === key || norm(o.subject) === key) || null;
}

export function isSelectableCourse(options, value) {
  const hit = findOption(options, value);
  return Boolean(hit && hit.selectable);
}

// The stored value (label or subject) if selectable, else the first
// selectable option in picker order, else null.
export function defaultCourse(options, stored) {
  if (!Array.isArray(options) || options.length === 0) return null;
  const hit = findOption(options, stored);
  if (hit && hit.selectable) return hit.label;
  const first = options.find((o) => o.selectable);
  return first ? first.label : null;
}

// Preselect rule for a server-supplied course (e.g. an invite's course):
// preselect it only if selectable; otherwise fall back to the default and
// say the course is not available yet.
export function preselectCourse(options, serverCourse) {
  const hit = findOption(options, serverCourse);
  if (hit && hit.selectable) return { label: hit.label, note: null };
  if (hit) return { label: defaultCourse(options, null), note: "That course is not available yet." };
  return { label: defaultCourse(options, null), note: null };
}

export const PICK_A_COURSE_MESSAGE = "Pick a course to play.";

// Handler guard: null when the picked course may be sent, else the message
// the UI must show WITHOUT making any RPC call.
export function guardPickedCourse(options, value) {
  return isSelectableCourse(options, value) ? null : PICK_A_COURSE_MESSAGE;
}
