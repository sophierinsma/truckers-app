# CLAUDE.md

Working agreements for Claude in this repository.

## About the project

A navigation app for truck drivers that turns the job into a game: route planning
with multiple stops, XP for driving well (never for speed), and a customizable 3D truck.

- App: React Native with Expo (tested on a phone with Expo Go, later a development build for the 3D map)
- Later: a Rust (Axum) server with PostgreSQL
- The app supports four languages: English (base), Dutch, German and French.
  Never hard-code user-facing text; put it in the translation files.
- Safety first: while driving the app shows only the map and the route.
  Everything else is available only when the truck is standing still.

## Working with Sophie

- Sophie is a freelance graphic designer who is learning to program.
  Explain things step by step, in plain language.
- Talk to her in English.
- Code, comments, commit messages and pull requests are in English.
- Build in small steps that she can test on her own phone.

## Git

- Commit as Sophie. Set this in the repo itself (the global setting gets reset):
  ```
  git config user.name "Sophie"
  git config user.email "336831206+sophierinsma@users.noreply.github.com"
  ```
- End every commit message with the `Co-Authored-By: Claude` line.
- Work on a branch, never directly on `main`. Sophie merges the pull requests herself.
- The concept document is not part of this repository. Only what we build goes here.
