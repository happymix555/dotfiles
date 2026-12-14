---
name: engineering-rules
description: Rules for structuring, testing, and checking a code change in C, Python, Rust, Go, or a web app. Covers building from the inner layer out, hand-written fakes, tests that do not depend on time, and which checks to run per language. Use when implementing a feature or a non-trivial fix, or when the implement skill briefs an author.
---

# Engineering rules

The project's own documented rules and existing style win over anything here.

## Shape the change

- Keep the diff small, and leave unrelated code alone.
- Start with the innermost part, the logic that depends on nothing else. Work outward, and wire the parts together last.
- Let the caller decide an interface: write down what the caller needs, then provide only that.
- Add an abstraction only when a test or a second real caller needs it.

## Test the behaviour

- Test what the change does, not how it does it. For a bug fix, first write a test that fails because of the bug.
- Add a test only if it can catch a fault the others would miss.
- Prefer small fakes written by hand to a mocking library.
- Never sleep in a test or rely on real time. Pass in a clock, or wait for an explicit signal.

## Run the checks

Use the project's own commands first: its Makefile, `package.json` scripts, CI file, or contributor guide. Fill gaps from [checks by language](references/checks.md), reading only the languages you changed.

1. Check formatting on the files you touched. Do not reformat the rest.
2. Build and lint with warnings as errors. If the project already has warnings, add no new ones.
3. Run the full test suite three times: two runs in different random orders and one run serially. If the suite is slow, run it once in full and run the affected tests three times.

Do not add a dependency or tool to the project just to run a check. If a tool is missing, skip that check and say so. Report each check with its real result.
