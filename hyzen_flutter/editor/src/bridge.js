const pending = new Map()
let sequence = 0
const chunkLength = 96 * 1024

export function connectBridge() {
  let picture = []
  window.pandaImage = (id, type, chunk, first, last) => {
    if (first) picture = []
    picture.push(chunk)
    if (last) {
      window.pandaReceive({ id, result: 'data:image/' + type + ';base64,' + picture.join('') })
      picture = []
    }
  }
  let parts = [],
    decoder
  window.pandaReceive = ({ id, result, error }) => {
    const handler = pending.get(id)
    if (!handler) return
    pending.delete(id)
    if (error) handler.reject(Error(error))
    else handler.resolve(result)
  }
  // Flutter sends integral groups of base64 quartets. Decode incrementally,
  // including multi-byte characters straddling two calls to evaluateJavascript.
  window.pandaChunk = (part, last, first = false) => {
    if (first || !decoder) {
      decoder = new TextDecoder()
      parts = []
    }
    const raw = atob(part),
      bytes = new Uint8Array(raw.length)
    for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i)
    parts.push(decoder.decode(bytes, { stream: !last }))
    if (!last) return
    const joined = parts.join('')
    decoder = null
    parts = []
    window.pandaReceive(JSON.parse(joined))
  }
}

// A method channel can carry an image or an Office file, but no individual
// WebView message should be that large. A synchronous loop keeps frames from
// concurrent calls contiguous. Never split a UTF-16 surrogate pair.
export function transmit(bridge, message) {
  const raw = JSON.stringify(message)
  if (raw.length <= chunkLength) {
    bridge.postMessage(raw)
    return
  }
  for (let offset = 0; offset < raw.length; ) {
    let end = Math.min(offset + chunkLength, raw.length)
    const unit = raw.charCodeAt(end - 1)
    if (unit >= 0xd800 && unit <= 0xdbff) end--
    bridge.postMessage(
      'P1:' + message.id + ':' + offset + ':' + raw.length + ':' + raw.slice(offset, end),
    )
    offset = end
  }
}
export function native(type, payload = {}) {
  return new Promise((resolve, reject) => {
    if (!window.PandaBridge) return reject(Error('Open this editor in Note Panda for Android.'))
    const id = ++sequence
    pending.set(id, { resolve, reject })
    try {
      transmit(window.PandaBridge, { id, type, ...payload })
    } catch (error) {
      pending.delete(id)
      reject(error)
    }
  })
}
const loading = new Map()
export function loadWriter(kind) {
  const src = kind + '-output.js'
  const writer = () => window.pandaWriters?.[kind]
  if (writer()) return Promise.resolve(writer())
  if (loading.has(kind)) return loading.get(kind)
  const attempt = new Promise((resolve, reject) => {
    const script = document.createElement('script')
    script.src = src
    script.onload = () =>
      writer() ? resolve(writer()) : reject(Error('Export engine unavailable.'))
    script.onerror = () => reject(Error('Could not load the local exporter.'))
    document.head.append(script)
  }).finally(() => loading.delete(kind))
  loading.set(kind, attempt)
  return attempt
}

export { base64 } from './blob.js'
