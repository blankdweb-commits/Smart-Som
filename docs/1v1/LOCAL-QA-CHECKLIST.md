# LOCAL QA CHECKLIST (TEST only, never LIVE)

Short, phone-friendly. Every check below runs against TEST.

## Start

- On the PC: `node scripts/dev/dev-on-test.mjs`
  It prints the local URL and a banner with the masked TEST ref.
- On your phone: `node scripts/dev/dev-on-test.mjs --lan`
  Then open the printed LAN URL (same Wi-Fi). Allow the Windows Firewall
  prompt for PRIVATE networks only.
- Or in Chrome on the PC: F12, Ctrl+Shift+M, pick 360x800, then iPhone SE,
  then 412x915. Repeat portrait and landscape.
- QA logins: `C:\polynurse-backup\20261209-am\qa-users.txt`
  (qa1 and qa2, 50 SC each. Keep this file private.)
- Do NOT tap any buy, top-up or Paystack button.
- Optional flags: `--verify` proves the served env is TEST, then stops.

## Courses

- Picker order: Pharmacology (Coming soon, not tappable, shows
  "Pharmacology questions are being prepared."), FON, Medsurg, Anatomy,
  Reproductive Health. Default is FON.
- Practise against each of the 3 bots (The House, Nurse Zainab, Prof. Apollo)
  in each of the 4 ready courses:
  - the questions belong to that course,
  - no coins move,
  - the result screen names the course.
- Reload on `/rumble/result/<matchId>`: the result is still there.
- From a second private window (qa2) challenge qa1:
  - the invite shows "Play FON", "Decline" and "Switch course",
  - Switch course declines first, then opens the picker.
- qa1 queues FON and qa2 queues Medsurg: they do not pair.

## Social panel on a phone

- The Leaderboard shows the 3 tabs (Beg for SC, Coins, Cosmetics) on one row
  at 360 px.
- Each tab opens its panel.
- The player card sheet scrolls, has a 44 px close button and a full-width
  Challenge button.
- No sideways scroll.
- Tapping an amount field does not zoom the page.
- Rotate to landscape: still works.

## Ranking back-path

- (a) Open DevTools, Network tab, filter "supabase": every request must go to
  the TEST host and none to the LIVE host. If one goes to LIVE, stop and
  report it.
- (b) Open Coins, then use Back to ranking.
- (c) Tap the active tab again (Coins while Coins is open) and see the same
  result.

## What to send back

- Screenshots, and the console lines (copy them as text).
- Keep the masked ref visible in the banner line.
