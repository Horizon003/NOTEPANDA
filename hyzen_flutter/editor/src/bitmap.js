export async function decodeImage(data) {
  if (!data || !/^data:image\/(png|jpeg|webp|jpg|gif);base64,/.test(data))
    throw Error('Unsupported picture. Choose a PNG, JPEG or WebP file.')
  const img = new Image()
  img.src = data
  try {
    await img.decode()
  } catch (_) {
    throw Error('Could not read this image.')
  }
  if (!img.naturalWidth || !img.naturalHeight) throw Error('Image size is unavailable.')
  return img
}
export async function croppedSource(source, crop = [0, 0, 1, 1], opacity = 1) {
  if (crop.join() === '0,0,1,1' && opacity === 1) return source
  const img = await decodeImage(source)
  const [x, y, w, h] = crop
  const width = img.naturalWidth,
    height = img.naturalHeight
  const canvas = document.createElement('canvas')
  canvas.width = Math.max(1, Math.round(w * width))
  canvas.height = Math.max(1, Math.round(h * height))
  const g = canvas.getContext('2d')
  g.globalAlpha = opacity
  g.drawImage(img, x * width, y * height, w * width, h * height, 0, 0, canvas.width, canvas.height)
  const data = canvas.toDataURL(
    opacity === 1 && source.startsWith('data:image/jpeg') ? 'image/jpeg' : 'image/png',
    0.94,
  )
  canvas.width = canvas.height = 1
  return data
}
