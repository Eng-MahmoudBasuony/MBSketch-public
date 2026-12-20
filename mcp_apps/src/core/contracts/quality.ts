import { z } from 'zod'
const index = z.number().int().positive()
const count = z.number().int().nonnegative()
const issue = z.object({
  scene: index,
  layer: index.optional(),
  seconds: z.number().nonnegative(),
  code: z.string(),
  reason: z.string().optional(),
})
const png = z
  .string()
  .max(4_000_000)
  .regex(/^iVBORw0KGgo[A-Za-z0-9+/]+=*$/)
export const comparison = z.object({ proposalId: z.string(), fixId: z.string(), index: count })
export const pair = z.tuple([png, png])
export type Pair = z.infer<typeof pair>
export type Compare = (r: Review, index: number) => Promise<Pair>
export const report = z.object({
  proposalId: z.string().min(1),
  technical: z.object({
    status: z.string(),
    counts: z.object({ composition: count, timing: count, hand: count }),
    issues: z.array(issue),
    omitted: count.optional(),
  }),
  visual: z.array(issue),
  reviewedFrames: count,
  status: z.enum(['expired', 'pending', 'reviewed', 'prepared', 'rejected', 'applied', 'unchanged']),
  changes: z.array(issue.extend({ action: z.string() })).optional(),
  overviewRemaining: count.optional(),
  before: png.optional(),
  after: png.optional(),
  fixId: z.string().min(1).optional(),
  verification: z
    .object({
      status: z.enum(['clear', 'warnings', 'partial']),
      issues: z.array(z.object({ code: z.string(), seconds: z.number().optional() })),
      reason: z.string().optional(),
      comparedFrames: count,
      decodedFrames: count,
      expectedFrames: count,
      checkedClips: count,
    })
    .optional(),
})
export const decision = z.object({
  status: z.enum(['applied', 'rejected']),
  proposalId: z.string().min(1),
})
export type Review = z.infer<typeof report>
export type Decision = z.infer<typeof decision> & { followUp?: 'requested' | 'context' | 'manual' }
