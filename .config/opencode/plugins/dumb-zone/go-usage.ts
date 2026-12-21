// Go allowance helpers stay host-free; missing readings stay missing, never a fabricated 0%.

import { finite, percentInRange, type PlanUsage, type QuotaWindow } from "./segments.ts"

/** Last successful Go reading, tied to the stored Go credential that produced it. */
export interface GoReading {
  credentialId: string
  fiveHour?: QuotaWindow
  weekly?: QuotaWindow
  /** Epoch ms of the last successful fetch; starts the ten-minute stale grace. */
  lastSuccessAt: number
}

/** Go readings plus the last failure. */
export interface GoCache {
  reading?: GoReading
  /** Epoch ms of the last failed refresh; cleared on success or sign-out. */
  failedAt?: number
}

const GO_STALE_GRACE_MS = 10 * 60_000

function parseResetsAt(value: unknown): number | undefined {
  if (typeof value === "string") {
    const parsed = Date.parse(value)
    return Number.isFinite(parsed) ? parsed : undefined
  }
  return finite(value) ? value : undefined
}

function readMeter(value: unknown): QuotaWindow | undefined {
  if (!value || typeof value !== "object") return undefined
  const raw = value as { percent?: unknown; resetsAt?: unknown }
  const percent = percentInRange(raw.percent) ? raw.percent : undefined
  const resetsAt = parseResetsAt(raw.resetsAt)
  if (percent === undefined && resetsAt === undefined) return undefined
  return { percent, resetsAt }
}

// Only the rolling (5h) and weekly (7d) Go meters are read; monthly meters and status flags are ignored.
function parseGoResponse(output: unknown): PlanUsage | undefined {
  const usage = (output as { usage?: unknown } | null | undefined)?.usage
  if (!usage || typeof usage !== "object") return undefined
  const raw = usage as { rolling?: unknown; weekly?: unknown }
  const rolling = readMeter(raw.rolling)
  const weekly = readMeter(raw.weekly)
  if (!rolling && !weekly) return undefined
  return { fiveHour: rolling, weekly }
}

/** Plan-agnostic cache shapes so Plus reuses the same identity, grace and reset handling as Go. */
export type PlanReading = GoReading
export type PlanCache = GoCache

/** A changed credential replaces the reading and drops its failure stamp; windows never merge across credentials. */
export function applyPlanSuccess(cache: PlanCache, credentialId: string, plan: PlanUsage, now: number): PlanCache {
  if (!credentialId) return {}
  const reading: PlanReading = { credentialId, fiveHour: plan.fiveHour, weekly: plan.weekly, lastSuccessAt: now }
  if (cache.reading?.credentialId !== credentialId) return { reading }
  return { ...cache, reading, failedAt: undefined }
}

export function applyGoSuccess(cache: GoCache, credentialId: string, output: unknown, now: number): GoCache {
  const plan = parseGoResponse(output)
  if (!plan) return {}
  return applyPlanSuccess(cache, credentialId, plan, now)
}

/** A transient failure retains the last successful reading. */
export function applyGoFailure(cache: GoCache, now: number): GoCache {
  return { ...cache, failedAt: now }
}

export const applyPlanFailure = applyGoFailure

/** Windows past resetsAt drop out; only a failed attempt marks cached readings stale, until the grace deadline. */
export function activeGoPlan(cache: GoCache, now: number): PlanUsage | undefined {
  const reading = cache.reading
  if (!reading) return undefined
  const hasFailure = finite(cache.failedAt)
  if (hasFailure && now >= reading.lastSuccessAt + GO_STALE_GRACE_MS) return undefined
  const live = (window: QuotaWindow | undefined): QuotaWindow | undefined => {
    if (!window) return undefined
    const resetsAt = window.resetsAt
    if (finite(resetsAt) && resetsAt <= now) return undefined
    return hasFailure ? { ...window, stale: true } : window
  }
  const fiveHour = live(reading.fiveHour)
  const weekly = live(reading.weekly)
  if (!fiveHour && !weekly) return undefined
  return { fiveHour, weekly }
}

/** The earliest reset instant still ahead of now, for scheduling one refresh. */
export function nextGoReset(cache: GoCache, now: number): number | undefined {
  const reading = cache.reading
  if (!reading) return undefined
  let next: number | undefined
  for (const window of [reading.fiveHour, reading.weekly]) {
    const resetsAt = window?.resetsAt
    if (!finite(resetsAt) || resetsAt <= now) continue
    if (next === undefined || resetsAt < next) next = resetsAt
  }
  return next
}

/** Plan-agnostic names for the Go cache readers; Plus uses these directly. */
export const activePlan = activeGoPlan
export const nextReset = nextGoReset
