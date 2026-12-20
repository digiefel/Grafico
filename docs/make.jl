# Builds the website of Grafico with Documenter.jl: the README as the home page, the gallery, and
# the reference of the exported names. The pages are written from the same sources as README.md and
# the gallery on GitHub, docs/README.jl and docs/gallery.jl, into docs/src, which git ignores.
#
#     julia --project=docs docs/make.jl
#
# On GitHub, the workflow .github/workflows/docs.yml runs this file and publishes the site on GitHub
# Pages from the branch gh-pages.

include("literate.jl")
using Documenter, Grafico

const src = joinpath(@__DIR__, "src")

write_page(joinpath(@__DIR__, "README.jl"), joinpath(src, "index.md"), joinpath(src, "readme"), "readme";
    replacements = ["(docs/readme/" => "(readme/", "(examples/gallery/README.md)" => "(gallery.md)",
        "(examples/states.jl)" => "(https://github.com/digiefel/Grafico/blob/main/examples/states.jl)",
        "(LICENSE.AlgebraOfGraphics)" => "(https://github.com/digiefel/Grafico/blob/main/LICENSE.AlgebraOfGraphics)"])
write_page(joinpath(@__DIR__, "gallery.jl"), joinpath(src, "gallery.md"), joinpath(src, "images"), "images")
write(joinpath(src, "reference.md"), """
# Reference

```@autodocs
Modules = [Grafico]
Private = false
```
""")

## The examples in docstrings run with Grafico loaded.
DocMeta.setdocmeta!(Grafico, :DocTestSetup, :(using Grafico); recursive = true)

makedocs(;
    sitename = "Grafico.jl",
    modules = [Grafico],
    pages = ["Home" => "index.md", "Gallery" => "gallery.md", "Reference" => "reference.md"],
    format = Documenter.HTML(; prettyurls = get(ENV, "CI", nothing) == "true", size_threshold = nothing),
    ## The pages come from Literate sources, whose code has already run; Documenter only checks links.
    checkdocs = :none,
    warnonly = true,
)

deploydocs(; repo = "github.com/digiefel/Grafico.git", devbranch = "main", push_preview = false)
