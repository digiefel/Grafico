# Writes README.md from docs/README.jl, and the gallery, examples/gallery/README.md, from
# docs/gallery.jl. Literate.jl runs every code block of a source, and the page shows each block with
# what it prints and the figure it returns. The figures are saved as PNG files next to the page:
# in docs/readme for the README, with its animations as GIF files, and in examples/gallery/images
# for the gallery.
#
#     julia --project=docs docs/make_readme.jl

using Literate, CairoMakie

CairoMakie.activate!(type = "png", px_per_unit = 1)

const root = dirname(@__DIR__)

# Run `source` and write its page to `page`, with its images in the folder `images`, which the page
# names as `link`.
function write_page(source, page, images, link)
    build = mktempdir()
    rm(images; force = true, recursive = true)
    mkpath(images)
    ## The animations of the README are written here by the source itself.
    ENV["GRAFICO_README_IMAGES"] = images
    name = splitext(basename(page))[1]
    Literate.markdown(source, build; name, execute = true, flavor = Literate.CommonMarkFlavor(), credit = false)
    markdown = read(joinpath(build, name * ".md"), String)
    for file in filter(endswith(".png"), readdir(build))
        mv(joinpath(build, file), joinpath(images, file))
        markdown = replace(markdown, "($file)" => "($link/$file)")
    end
    from = relpath(source, root)
    write(page, "<!-- Written by docs/make_readme.jl from $from: edit that file, not this one. -->\n\n" * markdown)
end

write_page(joinpath(@__DIR__, "README.jl"), joinpath(root, "README.md"), joinpath(@__DIR__, "readme"), "docs/readme")
write_page(joinpath(@__DIR__, "gallery.jl"), joinpath(root, "examples", "gallery", "README.md"),
    joinpath(root, "examples", "gallery", "images"), "images")
