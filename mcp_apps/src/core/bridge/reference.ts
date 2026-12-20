import type { Reference } from '../contracts/gallery'
import { chunkLimit } from '../contracts/upload'
type Response = { structuredContent?: unknown; isError?: boolean }

export async function previewFile(file: File): Promise<Reference> {
  const mimeType = file.type
  if (
    !file.size ||
    file.size > 4 * 1024 * 1024 ||
    (mimeType !== 'image/png' && mimeType !== 'image/jpeg')
  )
    throw Error('Invalid type or size')
  const bytes = new Uint8Array(await file.slice(0, 8).arrayBuffer())
  const signature = mimeType === 'image/png' ? [137, 80, 78, 71, 13, 10, 26, 10] : [255, 216, 255]
  if (signature.some((byte, i) => bytes[i] !== byte)) throw Error('Invalid signature')
  const src = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(String(reader.result))
    reader.onerror = () => reject(reader.error)
    reader.readAsDataURL(file)
  })
  const img = new Image()
  img.src = src
  await img.decode()
  return { data: src.split(',')[1], mimeType }
}

type Chunk = { offset: number; chunk: string; last: boolean }
export async function stage(image: Reference, upload: (part: Chunk) => Promise<Response>) {
  for (let start = 0; start < image.data.length; start += chunkLimit) {
    // The desktop adapter sends three HTTP requests per chunk (30 requests/s).
    if (start) await new Promise((resolve) => setTimeout(resolve, 125))
    const offset = (start / 4) * 3
    const chunk = image.data.slice(start, start + chunkLimit)
    const last = start + chunk.length === image.data.length
    const result = await upload({ offset, chunk, last })
    const body = result.structuredContent as { imageId?: string; nextOffset?: number } | undefined
    if (result.isError || !body) throw Error('Upload rejected')
    if (last && typeof body.imageId === 'string' && /^[a-z0-9_-]{1,128}$/i.test(body.imageId))
      return body.imageId
    if (last || body.nextOffset !== offset + (chunkLimit / 4) * 3) throw Error('Unexpected offset')
  }
  throw Error('Missing reference')
}
