# Food Wars

Design is in `docs/PLAN.md`, how to run everything is in `README.md`. Words belong in `text.cfg`, numbers in `scripts/rules.gd`.

## Commit and push

When a change is finished and its tests pass, commit it and push it to `main` without asking.

* Run the tests that cover what changed, and all of them (README, "Tests") after bigger changes or changes to shared code such as `main.gd`
* If a test fails, fix it first. If it can't be fixed, don't commit: say what fails
* Commit only what belongs to the change. Never commit `online_resources/`, `builds/`, passwords or keys
* Never force-push or rewrite what has been pushed. If `main` has moved on, pull first and test again
* Say in the reply what was committed

## Tests

On the Mac, run tests that open a window through `tests/quiet/run.sh`, so that they take neither focus nor mouse.
