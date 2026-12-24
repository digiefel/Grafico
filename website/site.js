// Fills and starts the parts of the page. The text is in index.html.
const $ = id => document.getElementById(id),
  root = document.documentElement

// The button at the end of the page changes the theme, and the reader's choice is kept. The three websites share it, because
// they have the same address up to the name of the package.
$('theme').onclick = () => {
  root.dataset.look = root.dataset.look === 'dark' ? 'light' : 'dark'
  try {
    localStorage.setItem('look', root.dataset.look)
  } catch {}
}

// The plot at the top. Each part that switches on and off is one digit in the names of the figures.
const on = [1, 1, 1, 0]
const part = (kind, text, k, more = '') =>
  k === undefined
    ? `<span class="${more}" style="--kind:var(--${kind})">${text}</span>`
    : `<button type="button" class="${more}" style="--kind:var(--${kind})" data-k="${k}">${text}</button>`
$('terms').innerHTML =
  part('data', 'data(trees) *') +
  part('map', 'mapping(:diameter, :height) *') +
  part('map', 'mapping(color = binned(:species)) *', 2) +
  part('map', 'mapping(col = :site) *', 3) +
  part('draw', '(visual(Scatter) +', 0) +
  part('draw', '&nbsp;visual(Smooth))', 1)
const show = () => {
  for (const b of $('terms').querySelectorAll('button')) b.setAttribute('aria-pressed', !!on[b.dataset.k])
  $('figure').innerHTML = ['light', 'dark']
    .map(
      t =>
        `<img loading="lazy" class="${t}" src="figs/trees-${on.join('')}-${t}.svg" alt="The height of trees against their diameter">`
    )
    .join('')
}
$('terms').onclick = e => {
  const b = e.target.closest('button')
  if (!b) return
  const k = +b.dataset.k
  on[k] = 1 - on[k]
  if (!on[0] && !on[1]) on[1 - k] = 1 // a plot needs one of the two visuals
  show()
}
show()
$('signs').innerHTML = [
  [
    'data',
    'M50 4V96M10 27L90 73M10 73L90 27',
    'times',
    'data(trees) * mapping(:diameter, :height) * visual(Scatter)',
    'Join the parts of one plot.'
  ],
  ['draw', 'M50 4V96M4 50H96', 'plus', 'visual(Scatter) + visual(Smooth)', 'Draw two layers on the same axes.'],
  ['map', 'M50 0V100', 'beside', 'points | bars', 'Put two plots side by side.'],
  ['both', 'M24 100L76 0', 'over', 'points / bars', 'Put one plot above another.']
]
  .map(
    ([kind, sign, file, code, text]) =>
      `<figure style="--kind:var(--${kind})"><svg viewBox="0 0 100 100" aria-hidden="true"><path d="${sign}"/></svg><h3>${text}</h3><code>${code}</code><img loading="lazy" src="figs/sign-${file}.svg" alt=""></figure>`
  )
  .join('')
$('plates').innerHTML = [
  ['charges', 6, 'The electric field of three charges', '#0b0f19', 420],
  ['weather', 6, 'A weather map, drawn with marks', '#f7f4ec', 420],
  ['periodic', 8, 'The periodic table, ranked by melting point', '#0b0f19', 460],
  ['antenna', 4, 'The beam of an antenna array', '#0b0f19', 460],
  ['attractor', 4, 'Two million points of an attractor', '#fff', 340],
  ['earthquakes', 4, 'How faults moved under a subduction zone', '#fff', 340],
  ['feynman', 4, 'A Feynman diagram', '#fff', 340]
]
  .map(
    ([file, w, text, bg, h]) =>
      `<figure style="--w:${w};--bg:${bg};--h:${h}px"><img loading="lazy" src="figs/${file}.webp" alt="${text}"><figcaption>${text}</figcaption></figure>`
  )
  .join('')

seek($('seek'), $('seek-now'))
// Small features, each with a sign made of flat shapes in the colours of the parts of a plot.
const sign = (...shapes) =>
  `<svg viewBox="0 0 56 56" aria-hidden="true">${shapes.map(([kind, d]) => `<path fill="var(--${kind})" d="${d}"/>`).join('')}</svg>`
$('also').innerHTML = [
  [
    sign(['text', 'M0 0h3v56h-3zM53 0h3v56h-3z'], ['map', 'M10 34h9v22h-9zM22 24h9v32h-9z'], ['draw', 'M34 10h9v46h-9z']),
    'Two y axes',
    'Layers with different units share one x axis, each with an axis of its own.'
  ],
  [
    sign(['data', 'M0 0h56v56h-56z'], ['map', 'M26 8h22v22h-22z'], ['draw', 'M31 21h4v5h-4zM37 15h4v11h-4z']),
    'A plot inside a plot',
    '<code>T</code> moves a whole plot and <code>U</code> changes its size, so an inset is a product like any other.'
  ],
  [
    sign(['edge', 'M0 13h56v4h-56zM0 39h56v4h-56z'], ['draw', 'M12 5h9v20h-9z'], ['map', 'M35 31h9v20h-9z']),
    'Sliders from a loop',
    '<code>@manipulate</code> turns each range of a loop into a slider, and each list into a menu.'
  ],
  [
    sign(['map', 'M0 40h56v16h-56z'], ['draw', 'M8 12h28v28h-28z'], ['data', 'M44 0h12v12h-12z']),
    'Three kinds of lengths',
    'Sizes in units of the data, in <code>pixels</code>, or <code>relative</code> to the axes, in the same mark.'
  ],
  [
    sign(['both', 'M0 0h26v26h-26zM30 30h26v26h-26z'], ['map', 'M30 0h26v26h-26zM0 30h26v26h-26z']),
    'Many panels, one legend',
    'Plots joined with <code>|</code> and <code>/</code> share their legends and line up their axes.'
  ],
  [
    sign(['data', 'M0 0h26v12h-26z'], ['map', 'M0 16h40v12h-40z'], ['draw', 'M0 32h18v12h-18z'], ['both', 'M22 32h34v12h-34z']),
    'Ask what a mark takes',
    '<code>show_channels(Band)</code> lists what columns can set in a band, or in any other kind of plot.'
  ],
  [
    sign(['edge', 'M0 0h34v44h-34z'], ['map', 'M11 6h34v44h-34z'], ['draw', 'M22 12h34v44h-34z']),
    'States in one SVG',
    '<code>save</code> writes several plots into one file. Their parts have the same labels, so a web page can move between them.'
  ],
  [
    sign(
      ['text', 'M0 53h56v3h-56z'],
      ['data', 'M4 36h10v17h-10z'],
      ['map', 'M18 26h10v27h-10z'],
      ['draw', 'M32 12h10v41h-10z'],
      ['both', 'M46 30h10v23h-10z']
    ),
    'Groups by value',
    '<code>binned(:diameter, 0:5:50)</code> cuts a column into groups, and each group is a colour, a bar or a panel.'
  ]
]
  .map(([sign, title, text]) => `<div>${sign}<h3>${title}</h3><p>${text}</p></div>`)
  .join('')

// A motion that the reader moves through: the frames are in one picture, three beside each other.
function seek(el, now) {
  const [frames, slider] = el.children
  const show = () => {
    const k = +slider.value
    frames.style.backgroundPosition = `${(k % 3) * 50}% ${Math.floor(k / 3) * 10}%`
    now.textContent = (k / 8).toFixed(1)
  }
  frames.style.setProperty('--light', 'url(figs/motion-light.webp)')
  frames.style.setProperty('--dark', 'url(figs/motion-dark.webp)')
  slider.oninput = show
  show()
}

for (const b of document.querySelectorAll('.copy'))
  b.onclick = async () => {
    try {
      await navigator.clipboard.writeText(b.parentNode.querySelector('pre').textContent)
      b.textContent = 'Copied'
    } catch {
      b.textContent = 'Not copied'
    }
    setTimeout(() => {
      b.textContent = 'Copy'
    }, 1500)
  }
