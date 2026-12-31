import { build } from 'esbuild'
import { readFile, writeFile, copyFile, readdir, mkdir } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import path from 'node:path'

process.chdir(fileURLToPath(new URL('.', import.meta.url)))
const out = '../assets/editor'
await mkdir(out, { recursive: true })
await copyFile('src/index.html', out + '/index.html')
const fonts = await Promise.all(
  ['Unbounded-700', 'Manrope-400', 'Manrope-500', 'Manrope-600', 'Manrope-700', 'Outfit-400', 'Outfit-500', 'Outfit-600', 'Outfit-700', 'Poppins-400', 'Poppins-700'].map(
    async (name) => {
      const data = await readFile('../assets/fonts/' + name + '.ttf', 'base64')
      const [family, weight] = name.split('-')
      return (
        '@font-face{font-family:' +
        family +
        ';font-weight:' +
        weight +
        ';src:url(data:font/ttf;base64,' +
        data +
        ') format("truetype")}'
      )
    },
  ),
)
// Metric-compatible OFL families keep Office font choices distinct offline
// on Android. Office export continues to use the requested family names.
const previews = {
  'DM Sans': 'dm-sans', Montserrat: 'montserrat', 'Open Sans': 'open-sans',
  'League Spartan': 'league-spartan', Anton: 'anton', 'Dancing Script': 'dancing-script',
  'Archivo Black': 'archivo-black', Roboto: 'roboto',
  Arial: 'arimo',
  Georgia: 'gelasio',
  'Times New Roman': 'tinos',
  'Courier New': 'cousine',
}
for (const [alias, id] of Object.entries(previews)) {
  for (const weight of [400, 700])
    for (const style of ['normal', 'italic']) {
      const file = id + '-latin-' + weight + '-' + style + '.woff2'
      if (!(await readdir('node_modules/@fontsource/' + id + '/files')).includes(file)) continue
      const data = await readFile(
        'node_modules/@fontsource/' + id + '/files/' + id + '-latin-' + weight + '-' + style + '.woff2',
        'base64',
      )
      fonts.push(
        '@font-face{font-family:"' +
          alias +
          '";font-style:' +
          style +
          ';font-weight:' +
          weight +
          ';src:url(data:font/woff2;base64,' +
          data +
          ') format("woff2");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD}',
      )
    }
}
await writeFile(
  out + '/editor.css',
  fonts.join('\n') + '\n' + (await readFile('src/editor.css', 'utf8')),
)
const result = await build({
  entryPoints: ['src/editor.js', 'src/word-output.js', 'src/slides-output.js', 'src/pdf-output.js'],
  outdir: out,
  bundle: true,
  platform: 'browser',
  format: 'iife',
  target: 'chrome94',
  // Preserve meaningful spaces in template strings (Markdown, PDF streams)
  // as escaped strings rather than literal line endings in generated sources.
  supported: { 'template-literal': false },
  minify: true,
  metafile: true,
  legalComments: 'eof',
  logLevel: 'info',
})
const cleanNotice = (text) =>
  text
    .replace(/\r\n?/g, '\n')
    .replace(/[ \t]+$/gm, '')
    .trimEnd() + '\n'
for (const [output, meta] of Object.entries(result.metafile.outputs)) {
  // Normalize the appended legal comments only. Never trim code or data.
  if (output.endsWith('.js')) {
    const contents = await readFile(output, 'utf8')
    const start = contents.lastIndexOf('\n/*! Bundled license information:')
    if (start >= 0)
      await writeFile(output, contents.slice(0, start) + cleanNotice(contents.slice(start)))
  }
  if (output.endsWith('-output.js') && meta.inputs['src/bridge.js']) {
    throw Error('Standalone exporters must not initialize the Flutter bridge.')
  }
}
const packages = new Set()
for (const file of Object.keys(result.metafile.inputs)) {
  if (!file.includes('node_modules/')) continue
  const root = file.slice(0, file.lastIndexOf('node_modules/') + 'node_modules/'.length)
  const tail = file.slice(root.length).split('/')
  packages.add(root + tail.slice(0, tail[0].startsWith('@') ? 2 : 1).join('/'))
}
const notices = []
for (const family of ['Outfit', 'Poppins', 'Unbounded', 'Manrope']) {
  notices.push(
    family + ' (OFL-1.1)\n' + (await readFile('../assets/fonts/' + family + '-OFL.txt', 'utf8')),
  )
}
for (const id of Object.values(previews)) packages.add('node_modules/@fontsource/' + id)
for (const dir of [...packages].sort()) {
  const pkg = JSON.parse(await readFile(path.join(dir, 'package.json'), 'utf8'))
  const license = (await readdir(dir)).find((name) =>
    /^li[cs]en[sc]e(\.md|\.txt|\.markdown)?$/i.test(name),
  )
  let text = license ? await readFile(path.join(dir, license), 'utf8') : ''
  if (pkg.name === 'jszip') text = text.split('GPL version 3')[0]
  if (pkg.name === 'isarray')
    text = (await readFile(path.join(dir, 'README.md'), 'utf8')).split('## License')[1]
  if (pkg.name === 'tiptap-pagination-plus') {
    // Upstream publishes its MIT identifier and author in package.json.
    text =
      'MIT License\n\nCopyright (c) ' +
      pkg.author +
      '\n\nPermission is hereby granted,' +
      (await readFile('node_modules/jszip/LICENSE.markdown', 'utf8'))
        .split('Permission is hereby granted,')[1]
        .split('GPL version 3')[0]
  }
  if (!text) {
    const fallback = 'licenses/' + pkg.name.replace('/', '-') + '.txt'
    text = await readFile(fallback, 'utf8').catch(() => {
      throw Error('License missing for ' + pkg.name + ' in ' + dir)
    })
  }
  notices.push([pkg.name + ' ' + pkg.version + ' (' + pkg.license + ')', text].join('\n'))
}
await writeFile(out + '/NOTICES.txt', cleanNotice(notices.join('\n\n')))
