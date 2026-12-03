# Commits

- Subject: `type(scope): summary`, scope required. The commit-msg hook in `.githooks/` enforces this.
- The scope is the area a user would recognise, not the goal ID: `launcher`, `lyrics`, `widgets`, `clipboard`, `windows`, `keyboard`, `dictation`, `settings`, `menubar`, `release`. Use `ci`, `repo` or `deps` for changes outside the app.
- `feat` and `fix` subjects become the release notes in `CHANGELOG.md` and the update dialog, so write them for someone using Mado. Changes a user won't notice are `refactor`, `test`, `docs`, `ci` or `chore`, which stay out of the notes.
- The goal shows up through `Closes #<issue>` or `Refs #<issue>` in the body, not in the subject.
- When a change finishes a goal, put `Closes #<issue>` in the PR description and on its own line at the end of the last commit body. GitHub closes the issue when the PR is merged into the default branch.
- Find the issue by goal ID: `gh issue list --repo taroj1205/mado --search "M0-02 in:title" --state all`.
- Use `Closes` only for the issue the commit actually completes. Never use it for a milestone tracker (`M0: 土台` and similar); those close when their sub-issues are done.
- A commit that only moves a goal forward does not close it. Reference it with `Refs #<issue>` instead.
