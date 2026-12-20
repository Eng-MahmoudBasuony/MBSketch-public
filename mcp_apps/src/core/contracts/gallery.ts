import { z } from 'zod'
import { previews } from './previews'

const style = z.object({
  styleId: z.string().refine((id) => Object.hasOwn(previews, id)),
  number: z.int().positive(),
  title: z.string().min(1),
  ar: z.string().min(1),
  palette: z
    .array(z.string().regex(/^#[a-f0-9]{6}$/i))
    .min(1)
    .max(6),
  sample: z.enum(['native_drawing', 'bundled_ftp_image']),
})
export type Style = z.infer<typeof style>
export type Reference = { mimeType: 'image/png' | 'image/jpeg'; data: string }
export type Choice = { style: Style } | { reference: Reference }
export function thumbnail(item: Style) {
  return previews[item.styleId as keyof typeof previews]
}
export function parseGallery(value: unknown) {
  const { styles } = z.object({ styles: z.array(style).min(1) }).parse(value)
  for (const field of ['styleId', 'number'] as const) {
    if (new Set(styles.map((item) => item[field])).size !== styles.length) throw Error('Duplicate style')
  }
  return styles
}
