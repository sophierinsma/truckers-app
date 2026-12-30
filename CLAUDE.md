# CLAUDE.md

Working agreements for Claude in this repository.

## About the project

A navigation app for truck drivers that turns the job into a game: route planning
with multiple stops, XP for driving well (never for speed), and a customizable 3D truck.

- Two native apps: iOS with SwiftUI in `ios/`, later Android in `android/`. They copy the
  Expo app 1:1 (design: `docs/superpowers/specs/2026-12-23-native-rewrite-design.md`).
  `src/` and `App.tsx` are that Expo app: reference only, don't change them.
  `assets/` holds the original pictures and the truck model. See `AGENTS.md` for how to build.
- Later: a Rust (Axum) server with PostgreSQL
- The app supports four languages: English (base), Dutch, German and French.
  Never hard-code user-facing text; put it in the translation files.
- Safety first: while driving the app shows only the map and the route.
  Everything else is available only when the truck is standing still.

## Git

- Commit as the person you are working for, so git shows who made what.
  Set this in the repo itself (the global setting gets reset):
  - Sophie:
    ```
    git config user.name "Sophie"
    git config user.email "336831206+sophierinsma@users.noreply.github.com"
    ```
  - Chris: his own name and email. Ask him for them if they aren't set yet, and never
    commit his work as Sophie.
  - Not sure who you are working for? Ask before the first commit.
- End every commit message with the `Co-Authored-By: Claude` line.
- Do not add a `Claude-Session` link to commits or pull requests.
- There are two branches: `main` and `dev`, and during the native rewrite `native-rewrite`.
  Do the rewrite on `native-rewrite` and all other work on `dev`, never directly on `main`,
  and don't create other branches.
- `native-rewrite` goes to `dev` with a pull request once both apps are done and Sophie agrees.
- Sophie merges `dev` into `main` herself, with a pull request, when she is happy with it.
- The concept document is not part of this repository. Only what we build goes here.
