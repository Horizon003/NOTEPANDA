export function base64(blob) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(reader.result.split(',')[1])
    reader.onerror = () => reject(Error('Could not read generated file.'))
    reader.readAsDataURL(blob)
  })
}
