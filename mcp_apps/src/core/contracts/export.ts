import { z } from 'zod'
import type { FromSchema } from 'json-schema-to-ts'
import { statusSchema, resultSchema } from './generated'

export type Snapshot = FromSchema<typeof statusSchema>
type Result = FromSchema<typeof resultSchema>
export type Files = Omit<Result, keyof Snapshot>
export type Response = { structuredContent?: unknown; isError?: boolean }

const snapshot = z.fromJSONSchema(
  statusSchema as unknown as z.core.JSONSchema.JSONSchema,
) as z.ZodType<Snapshot>
const delivery = z.fromJSONSchema(
  resultSchema as unknown as z.core.JSONSchema.JSONSchema,
) as z.ZodType<Result>

export function parse(reply: Response, id?: string, requireFiles = false) {
  if (reply.isError) throw Error('Tool failed')
  const result = delivery.safeParse(reply.structuredContent)
  const files = result.data
  if (requireFiles && !files) throw Error('Missing output files')
  const data = files ?? snapshot.parse(reply.structuredContent)
  if (id && id !== data.proposalId) throw Error('Proposal changed')
  if (files && data.status !== 'completed') throw Error('Unexpected files')
  return { data, files }
}
