# Writes README.md from docs/README.jl, and the gallery, examples/gallery/README.md, from
# docs/gallery.jl, for GitHub to show. The images go in docs/readme for the README and in
# examples/gallery/images for the gallery.
#
#     julia --project=docs docs/make_readme.jl

include("literate.jl")

write_page(joinpath(@__DIR__, "README.jl"), joinpath(root, "README.md"), joinpath(@__DIR__, "readme"), "docs/readme")
write_page(joinpath(@__DIR__, "gallery.jl"), joinpath(root, "examples", "gallery", "README.md"),
    joinpath(root, "examples", "gallery", "images"), "images")
