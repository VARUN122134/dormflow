# UCE IT — Future Setup Plan (test branch)

Status: planning only. Nothing here is launched, published or merged.
Branch: `future` (local). Base commit: `802b641`.
Date: 10 December 2026.

---

## 1. Purpose

Use this branch to try future work without touching the app that is live now.
"Live now" means:

- `master` branch, commit `802b641`.
- Web app: https://varun122134.github.io/dormflow/app/
- Landing page and APK: https://varun122134.github.io/dormflow/
- Supabase project `ytyvrnfeqeuxorcmjnst` (the real data).

## 2. The rules for this branch

1. `master` changes only when you say "merge it" or "launch it".
2. Nothing is pushed, published or deployed from `future`.
3. The live Supabase project gets no schema change and no test rows.
   All tests use a copy or a sandbox (see phase 1).
4. Each test leaves no data behind. Delete the rows you made, or use the copy.
5. If a test goes wrong, `git checkout master` and the live app is unchanged.

## 3. Phases

### Phase 0 — Isolation (done)

- [x] Branch `future` made from `802b641`.
- [x] This plan written on the branch.
- [x] Live site, APK and database untouched.

### Phase 1 — Test space

- [ ] Choose the test space:
  - a) A second Supabase project `uce-it-test` (free plan), or
  - b) The live project with test accounts and rows you can delete.
- [ ] Copy the schema to the test space.
- [ ] Add 5 test users per role, with fixed passwords.
- [ ] Write a short test checklist per role.

### Phase 2 — Build

- [ ] Get the feature list from you (not written yet).
- [ ] Order the list by value and by risk.
- [ ] Build one item at a time, test it, then commit on `future`.

### Phase 3 — Review

- [ ] You test the branch on a local dev server.
- [ ] I write a short change report: what changed, what failed, what is not tested.

### Phase 4 — Publish (only when you say so)

- [ ] Merge `future` into `master`.
- [ ] Build the web bundle, the APK and the manual PDF.
- [ ] Push to `master` and confirm the live site serves the new files.

## 4. What I need from you

1. The feature list for the future setup. One line per item is enough.
2. The test space choice in phase 1: a new Supabase project, or the live one.
3. Any rule that must not change (for example: the login method, the role names).

## 4a. Where we stopped (10 December 2026, paused)

The UI redesign is done on this branch and tested in the browser. The look was
changed again to a sea green / sky blue theme, with a new launch screen.

- Commit `073fa00` holds the latest look (sea green theme + new splash screen).
  The earlier look is `f6642ce` (violet theme). The old look is `8b4d57c`.
- Files changed: `index.html`, `src/styles/tokens.css`, `global.css`,
  `components.css`, `future.css`, and `src/router.js` (fade and top of page).
  `src/pages/splash.js` markup is unchanged; the splash style lives in
  `future.css`.
- Build passes. No console errors on the splash, login and student screens.
- Nothing is merged, pushed, published or rebuilt as an APK.

### To resume

1. `git checkout future`
2. `npm run dev`
3. Open http://127.0.0.1:5173

### Open items when we start again

- Restyle the admin sidebar menus (still the old plain list).
- Look at the mobile keyboard over the login form and the apply form.
- Measure the real speed on a phone, then report a number.
- Rebuild the APK and the web bundle only after you say "merge".

## 5. Safety checklist (run before any publish)

- [ ] `git branch --show-current` shows `future`.
- [ ] No test rows in the live database.
- [ ] No test passwords in the code.
- [ ] The manual PDF and the landing page still match the app version.
