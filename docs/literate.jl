# Runs a Literate.jl source and writes the page it makes. Literate.jl runs every code block of the
# source, and the page shows each block with what it prints and the figure it returns. The figures
# are saved as PNG files in a folder of images; the source writes its animations there too, as GIF
# files, into the folder that the variable `GRAFICO_README_IMAGES` names.

using Literate, CairoMakie

CairoMakie.activate!(type = "png", px_per_unit = 1)

const root = dirname(@__DIR__)

# Run `source` and write its page to `page`, with its images in the folder `images`, which the page
# names as `link`. `replacements` are pairs of text to replace in the page, such as links that the
# source writes for another place.
function write_page(source, page, images, link; replacements = Pair{String,String}[])
    build = mktempdir()
    rm(images; force = true, recursive = true)
    mkpath(images)
    ENV["GRAFICO_README_IMAGES"] = images
    name = splitext(basename(page))[1]
    Literate.markdown(source, build; name, execute = true, flavor = Literate.CommonMarkFlavor(), credit = false)
    markdown = read(joinpath(build, name * ".md"), String)
    for file in filter(endswith(".png"), readdir(build))
        mv(joinpath(build, file), joinpath(images, file))
        markdown = replace(markdown, "($file)" => "($link/$file)")
    end
    markdown = replace(markdown, replacements...)
    from = relpath(source, root)
    mkpath(dirname(page))
    write(page, "<!-- Written from $from: edit that file, not this one. -->\n\n" * markdown)
end
