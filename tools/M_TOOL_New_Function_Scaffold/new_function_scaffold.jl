# tools/new_function_scaffold.jl
#
# Scaffolder for LocalSignalAttributes.jl
#
#   julia tools/new_function_scaffold.jl [--dry-run] <function_name> [tutorial_name]
#
# or from the REPL:
#
#   include("tools/new_function_scaffold.jl")
#   new_function("timeslice")                          # function only, no tutorial
#   new_function("timeslice", "generate_synthetics")   # + append to that tutorial if it exists,
#                                                      #   otherwise create it and register it
#   new_function("timeslice"; dry_run=true)            # show what would change, write nothing
#
# What it does (matching this repo's layout):
#   src/<CamelCase>.jl          new file: function stub with a docstring (Documenter @autodocs picks it up)
#   src/<Package>.jl            adds include("<CamelCase>.jl") and the name to the export list
#   test/runtests.jl            adds an empty @testset "<name>" inside the top-level testset
#   docs/src/Tutorial/<t>.md    only if a tutorial name is given:
#                                 exists     -> appends a bullet at the bottom
#                                 not exists -> creates it from a template
#   docs/make.jl                only when a NEW tutorial is created: adds it to `pages`
#
# Everything is computed in memory first and checked; nothing is written unless every step succeeds.

using TOML

const ROOT         = dirname(@__DIR__)   # tools/ sits at the repo root
const PKGNAME      = TOML.parsefile(joinpath(ROOT, "Project.toml"))["name"]
const SRC_DIR      = joinpath(ROOT, "src")
const MODULE_FILE  = joinpath(SRC_DIR, "$PKGNAME.jl")
const TEST_FILE    = joinpath(ROOT, "test", "runtests.jl")
const MAKE_FILE    = joinpath(ROOT, "docs", "make.jl")
const TUTORIAL_DIR = joinpath(ROOT, "docs", "src", "Tutorial")

rel(p) = relpath(p, ROOT)
camelcase(name) = join(uppercasefirst.(split(name, '_')))               # smooth_division -> SmoothDivision
titlecase_words(s) = join(uppercasefirst.(split(s, r"[_ ]+")), " ")    # generate_synthetics -> Generate Synthetics
leading_ws(l) = match(r"^\s*", l).match

# ---------------------------------------------------------------- templates

src_template(name) = """
    \"\"\"
        $name(x)

    TODO: one-line description.

    Arguments:
    - `x`: TODO

    Returns:
    - TODO
    \"\"\"
    function $name(x)
        error("$name not implemented yet")
    end
    """

# Used only when a tutorial is created from scratch.
tutorial_template(name, base) = """
    # $(titlecase_words(base))

    TODO: one or two sentences on what this tutorial covers.

    ---

    ## Function: `$name`

    ```julia-repl
    using LocalSignalAttributes

    # TODO: build an input and call the function
    y = $name(x)
    ```

    ### Output

    TODO: describe what the result looks like.
    """

# ---------------------------------------------------------------- text edits

# Add include(...) after the last include, and the name to the end of the export list.
function edit_module(text, name)
    lines = String.(split(text, '\n'))
    i_exp = findfirst(l -> startswith(strip(l), "export"), lines)
    i_inc = findlast(l -> startswith(strip(l), "include("), lines)
    (i_exp === nothing || i_inc === nothing) &&
        error("Couldn't find include(...) and export lines in $(rel(MODULE_FILE))")

    i_last = i_exp                                   # last line of a multi-line export
    while endswith(rstrip(lines[i_last]), ",") && i_last < length(lines)
        i_last += 1
    end
    indent = i_last == i_exp ? " "^7 : leading_ws(lines[i_last])
    lines[i_last] = rstrip(lines[i_last]) * ","

    inserts = [(i_inc + 1, "include(\"$(camelcase(name)).jl\")"),
               (i_last + 1, "$(indent)$name")]
    for (pos, line) in sort(inserts; rev=true)       # highest index first so positions stay valid
        insert!(lines, pos, line)
    end
    return join(lines, '\n')
end

# Add an empty testset just before the final `end` (closing the top-level @testset).
function edit_tests(text, name)
    lines = String.(split(text, '\n'))
    i_end = findlast(l -> rstrip(l) == "end", lines)
    i_end === nothing &&
        error("Couldn't find the closing `end` of the top-level testset in $(rel(TEST_FILE))")
    stub = ["",
            "   @testset \"$name\" begin",
            "      # known-answer test",
            "      # edge cases",
            "      # type/shape preservation (Float32 stays Float32, output size)",
            "      @test_skip false",
            "   end"]
    return join([lines[1:i_end-1]; stub; lines[i_end:end]], '\n')
end

# Register a new tutorial page under the "Tutorial" => [ ... ] entry of docs/make.jl.
function edit_make(text, base)
    lines = String.(split(text, '\n'))
    i_t = findfirst(l -> occursin("\"Tutorial\" => [", l), lines)
    i_t === nothing &&
        error("Couldn't find `\"Tutorial\" => [` in $(rel(MAKE_FILE)); add the page by hand")
    i_close = findnext(l -> strip(l) in ("],", "]"), lines, i_t + 1)
    i_close === nothing && error("Couldn't find the end of the Tutorial list in $(rel(MAKE_FILE))")
    indent = leading_ws(lines[i_close - 1])
    entry  = "$(indent)\"$(titlecase_words(base))\" => \"Tutorial/$base.md\","
    return join([lines[1:i_close-1]; entry; lines[i_close:end]], '\n')
end

# ---------------------------------------------------------------- main entry point

function new_function(name::AbstractString, tutorial::Union{AbstractString,Nothing}=nothing;
                      dry_run::Bool=false)
    occursin(r"^[a-z][a-z0-9_]*$", name) ||
        error("Function name should be snake_case (letters, digits, underscores); got \"$name\"")

    src_path = joinpath(SRC_DIR, camelcase(name) * ".jl")
    isfile(src_path) && error("$(rel(src_path)) already exists")
    test_text = read(TEST_FILE, String)
    occursin("@testset \"$name\"", test_text) &&
        error("$(rel(TEST_FILE)) already has a testset named \"$name\"")

    plan = Tuple{String,String,String}[]             # (path, new contents, verb)
    push!(plan, (src_path,    src_template(name),                           "create "))
    push!(plan, (MODULE_FILE, edit_module(read(MODULE_FILE, String), name), "update "))
    push!(plan, (TEST_FILE,   edit_tests(test_text, name),                  "update "))

    if tutorial !== nothing
        base  = replace(tutorial, r"\.md$" => "")
        tpath = joinpath(TUTORIAL_DIR, base * ".md")
        if isfile(tpath)                             # exists: append a bullet at the bottom
            entry = "- `$name`: TODO describe how `$name` is used in this tutorial"
            txt   = read(tpath, String)
            push!(plan, (tpath, (endswith(txt, "\n") ? txt : txt * "\n") * entry * "\n", "append "))
        else                                         # doesn't exist: create it and register it
            push!(plan, (tpath, tutorial_template(name, base), "create "))
            push!(plan, (MAKE_FILE, edit_make(read(MAKE_FILE, String), base), "update "))
        end
    end

    for (path, content, verb) in plan
        if !dry_run
            mkpath(dirname(path))
            write(path, content)
        end
        println(dry_run ? "[dry run] would " : "", verb, rel(path))
    end

    if !dry_run
        println("\nNext: replace the TODOs, then `git diff` to review.")
        println("Tests: julia --project -e 'using Pkg; Pkg.test()'")
    end
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    dry  = "--dry-run" in ARGS
    args = filter(!=("--dry-run"), ARGS)
    1 <= length(args) <= 2 ||
        error("usage: julia tools/new_function_scaffold.jl [--dry-run] <function_name> [tutorial_name]")
    new_function(args...; dry_run=dry)
end