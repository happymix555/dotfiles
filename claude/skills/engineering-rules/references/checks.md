# Checks by language

These are fallbacks for when the project does not define its own commands.

## C

- Format: `clang-format --dry-run --Werror <files>`, only if the project has a `.clang-format`.
- Build: `-Wall -Wextra -Werror`.
- Test: build once with `-fsanitize=address,undefined -g` and run the tests on that build. With CTest, use `ctest --output-on-failure --schedule-random`, then `ctest -j1` for the serial run.
- Review by hand: the size of every buffer, who frees each allocation, and every unchecked return value.
- Cross-compiled or embedded code: run what the host can run, and say what still needs hardware.

## Python

- Run tools through the project's environment, such as `uv run` or `.venv/bin/`.
- Format and lint: `ruff format --check <files>` and `ruff check <files>`.
- Types: the project's type checker. Otherwise `pyrefly check` if the code has type hints.
- Test: `pytest`. Random order needs the `pytest-randomly` plugin (`-p randomly --randomly-seed=1`). Without it, repeat the plain run.

## Rust

- Format: `cargo fmt --check`.
- Lint: `cargo clippy --all-targets -- -D warnings`.
- Test: `cargo test`. Serial: `cargo test -- --test-threads=1`. Stable Rust cannot shuffle tests, so repeat the plain run.

## Go

- Format: `gofmt -l <files>` prints nothing when the files are clean.
- Lint: `go vet ./...`.
- Test: `go test -race -count=1 -shuffle=1 ./...`, then again with `-shuffle=2`. Serial: `go test -count=1 -p 1 -parallel 1 ./...`.

## Web app

- Use the package manager that matches the lockfile.
- Run the `format`, `lint`, `typecheck`, `test`, and `build` scripts that exist in `package.json`. Without a type-check script, use `tsc --noEmit` if there is a `tsconfig.json`.
- Vitest: `vitest run --sequence.shuffle --sequence.seed=1`. Serial: `vitest run --no-file-parallelism`.
- Jest: `jest --randomize --seed=1`. Serial: `jest --runInBand`.
- For a visible change, open the page and check it. If you cannot, say so.
