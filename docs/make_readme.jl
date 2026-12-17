# Writes README.md from docs/README.jl: Literate.jl runs every code block of the source, and the
# README shows each block with what it prints and the figure it returns. The figures are saved as
# PNG files in docs/readme, and its animations as GIF files.
#
#     julia --project=docs docs/make_readme.jl

using Literate, CairoMakie

CairoMakie.activate!(type = "png", px_per_unit = 1)

const root = dirname(@__DIR__)
const images = joinpath(@__DIR__, "readme")
const build = mktempdir()

rm(images; force = true, recursive = true)
mkpath(images)
# The animations of the README are written here by the source itself.
ENV["GRAFICO_README_IMAGES"] = images

Literate.markdown(joinpath(@__DIR__, "README.jl"), build; name = "README", execute = true,
    flavor = Literate.CommonMarkFlavor(), credit = false)

function move_images(markdown)
    for file in filter(endswith(".png"), readdir(build))
        mv(joinpath(build, file), joinpath(images, file))
        markdown = replace(markdown, "($file)" => "(docs/readme/$file)")
    end
    return markdown
end

write(joinpath(root, "README.md"),
    "<!-- Written by docs/make_readme.jl from docs/README.jl: edit that file, not this one. -->\n\n" *
    move_images(read(joinpath(build, "README.md"), String)))
