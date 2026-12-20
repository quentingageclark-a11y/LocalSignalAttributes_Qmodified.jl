# Using the new_function_scaffold package maintanance tool in LocalSignalAttributes.jl

The `LocalSignalAttributes.jl` package provides tools to generate synthetic seismic signals. This guide demonstrates how to use the developer tools to more effectivley manage and add new functions. This guide specifically focuses on the tool new_function_scaffold. 

---

## Function: `new_function_scaffold`

Creates the boilerplate for a new function in LocalSignalAttributes.jl so no setup step is forgotten. It generates placeholders only. You still write the function, its docstring, and its tests.

## What it does

| File | Change |
|------|--------|
| `src/<CamelCase>.jl` | Creates a function stub with a docstring (Documenter's `@autodocs` builds the API reference from docstrings) |
| `src/LocalSignalAttributes.jl` | Adds an `include(...)` line and adds the function to the `export` list |
| `test/runtests.jl` | Adds an empty `@testset` inside the top-level testset |
| `docs/src/Tutorial/<tutorial>.md` | Optional: appends a bullet to an existing tutorial, or creates a new one |
| `docs/make.jl` | Only when a new tutorial is created: registers it in `pages` |

File names follow the repo convention: `smooth_division` goes in `src/SmoothDivision.jl`.

Nothing is written unless every step can be completed. If a file doesn't match what the script expects, it stops with an error and changes nothing.

## Usage

Run from the repository root:

```bash
julia tools/new_function_scaffold.jl [--dry-run] <function_name> [tutorial_name]
```

- `function_name`: snake_case, e.g. `timeslice`
- `tutorial_name`: optional, snake_case, `.md` is optional
- `--dry-run`: show what would change without writing anything

### Examples

```bash
# Preview only
julia tools/new_function_scaffold.jl --dry-run timeslice

# Function only, no tutorial
julia tools/new_function_scaffold.jl timeslice

# Also append to an existing tutorial
julia tools/new_function_scaffold.jl timeslice generate_synthetics

# Also create a new tutorial (registered in docs/make.jl)
julia tools/new_function_scaffold.jl timeslice seismic_filtering
```

If the named tutorial exists, a bullet is appended at the bottom. If it doesn't, a new tutorial is created. A misspelled tutorial name creates a new tutorial instead of appending, so check with `--dry-run` first.

### From the Julia REPL

```julia
include("tools/new_function_scaffold.jl")

new_function("timeslice")
new_function("timeslice", "generate_synthetics")
new_function("timeslice"; dry_run=true)
```

## Example output

```
create  src/Timeslice.jl
update  src/LocalSignalAttributes.jl
update  test/runtests.jl
create  docs/src/Tutorial/seismic_filtering.md
update  docs/make.jl
```

## After running it

1. Review the changes with `git diff`.
2. Replace every `TODO` in the new files.
3. Write real tests and remove `@test_skip false`.
4. Run the tests: `julia --project -e 'using Pkg; Pkg.test()'`

## Errors

| Message | Meaning |
|---------|---------|
| `Function name should be snake_case ...` | The name has capitals, spaces, or symbols |
| `src/<File>.jl already exists` | The function was already scaffolded |
| `... already has a testset named ...` | A testset with that name is already in `runtests.jl` |
| `Couldn't find ...` | A file no longer has the layout the script expects |

To undo a run, use `git restore .` and delete any new files it created.