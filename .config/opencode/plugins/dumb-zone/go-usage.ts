// Go allowance helpers stay host-free; missing readings stay missing, never a fabricated 0%.

import { finite, percentInRange, type PlanUsage, type QuotaWindow } from "./segments.ts"

/** Last successful Go reading, tied to the Console workspace that produced it. */
export interface GoReading {
  workspaceId: string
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

function readMeter(value: unknown): QuotaWindow | undefined {
  if (!value || typeof value !== "object") return undefined
  const raw = value as { percent?: unknown; resetsAt?: unknown }
  const rawPercent = raw.percent
  const rawResetsAt = raw.resetsAt
  const percent = percentInRange(rawPercent) ? rawPercent : undefined
  const resetsAt = finite(rawResetsAt) ? rawResetsAt : undefined
  if (percent === undefined && resetsAt === undefined) return undefined
  return { percent, resetsAt }
}

// Only the rolling (5h) and weekly (7d) Go meters are read; monthly meters and Console budgets are ignored.
function parseGoResponse(output: unknown): { workspaceId?: string; plan?: PlanUsage } {
  const data = (output as { data?: unknown } | null | undefined)?.data
  if (!data || typeof data !== "object") return {}
  const info = data as { workspace?: { id?: unknown }; go?: unknown }
  const workspaceId =
    typeof info.workspace?.id === "string" && info.workspace.id.length > 0
      ? info.workspace.id
      : undefined
  if (!workspaceId) return {}
  const go = info.go
  if (!go || typeof go !== "object") return { workspaceId }
  const rolling = readMeter((go as { rolling?: unknown }).rolling)
  const weekly = readMeter((go as { weekly?: unknown }).weekly)
  if (!rolling && !weekly) return { workspaceId }
  return { workspaceId, plan: { fiveHour: rolling, weekly } }
}

/** A changed workspace replaces the reading and drops its failure stamp; windows never merge across workspaces. */
export function applyGoSuccess(cache: GoCache, output: unknown, now: number): GoCache {
  const { workspaceId, plan } = parseGoResponse(output)
  if (!workspaceId || !plan) return {}
  const reading: GoReading = { workspaceId, fiveHour: plan.fiveHour, weekly: plan.weekly, lastSuccessAt: now }
  if (cache.reading?.workspaceId !== workspaceId) return { reading }
  return { ...cache, reading, failedAt: undefined }
}

/** A transient failure retains the last successful reading. */
export function applyGoFailure(cache: GoCache, now: number): GoCache {
  return { ...cache, failedAt: now }
}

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
