# FitFlex mobile app

Before every push, run `bash scripts/quick-check.sh` and fix what it finds. It takes a minute or two; the run on GitHub
takes about 20, and a failed run there sends an email.

- It compares with `release-candidate`. For a branch that goes to `main`, name it: `bash scripts/quick-check.sh main`. Otherwise it runs far more than the change needs.
- It needs Flutter, the version named in `.github/workflows/build-flutter.yml`. Exit code 2 means it could not run, which is not a pass: say so in the pull request.
- It runs part of the tests only. Merge on a green GitHub run, never on this alone.
