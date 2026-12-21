// OpenCode Go allowance readings for the footer's subscription line.
// Pure state/presentation helpers (no OpenCode host imports) so the TUI entry
// only owns scheduling and the authenticated client call.
//
// GET /api/experimental/usage/limits returns a null workspace when no Console
// workspace is signed in, otherwise a workspace with optional Go meters. Only
// the rolling (5h) and weekly (7d) meters are read; monthly meters and Console
// budgets are ignored. Missing data stays missing — never a fabricated 0%.

import type { PlanUsage, QuotaWindow } from "./segments.ts"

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

/** How long a cached reading stays marked ~ after a failed refresh. */
export const GO_STALE_GRACE_MS = 10 * 60_000

function meter(value: unknown): QuotaWindow | undefined {
  if (!value || typeof value !== "object") return undefined
  const raw = value as { percent?: unknown; resetsAt?: unknown }
  const percent =
    typeof raw.percent === "number" && Number.isFinite(raw.percent)
      ? Math.max(0, Math.min(100, raw.percent))
      : undefined
  const resetsAt =
    typeof raw.resetsAt === "number" && Number.isFinite(raw.resetsAt) ? raw.resetsAt : undefined
  if (percent === undefined && resetsAt === undefined) return undefined
  return { percent, resetsAt }
}

/** Read the Go rolling/weekly windows out of a usage/limits response. */
export function parseGoResponse(output: unknown): { workspaceId?: string; plan?: PlanUsage } {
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
  const rolling = meter((go as { rolling?: unknown }).rolling)
  const weekly = meter((go as { weekly?: unknown }).weekly)
  if (!rolling && !weekly) return { workspaceId }
  return { workspaceId, plan: { fiveHour: rolling, weekly } }
}

/**
 * Apply a successful response. Null data, an absent Go allowance, or a
 * different workspace clears the cache instead of merging old windows in.
 */
export function applyGoSuccess(output: unknown, now: number): GoCache {
  const { workspaceId, plan } = parseGoResponse(output)
  if (!workspaceId || !plan) return {}
  // Replacing the whole reading also handles a workspace.id change: the old
  // workspace's windows never carry over into the new one.
  return {
    reading: { workspaceId, fiveHour: plan.fiveHour, weekly: plan.weekly, lastSuccessAt: now },
  }
}

/** A transient failure retains the last successful reading. */
export function applyGoFailure(cache: GoCache, now: number): GoCache {
  return { ...cache, failedAt: now }
}

/**
 * The Go plan as valid at now: a window past its reset instant reads as absent.
 * Only an actual failed attempt marks cached readings stale; idle age alone
 * leaves them fresh. Stale readings keep a ~ marker until their last-success
 * deadline, then disappear so the footer shows the unknown dash locally.
 */
export function activeGoPlan(cache: GoCache, now: number): PlanUsage | undefined {
  const reading = cache.reading
  if (!reading) return undefined
  const stale = typeof cache.failedAt === "number" && Number.isFinite(cache.failedAt)
  if (stale && now >= reading.lastSuccessAt + GO_STALE_GRACE_MS) return undefined
  const live = (window: QuotaWindow | undefined): QuotaWindow | undefined => {
    if (!window) return undefined
    if (typeof window.resetsAt === "number" && Number.isFinite(window.resetsAt) && window.resetsAt <= now) {
      return undefined
    }
    return stale ? { ...window, stale: true } : window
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
    if (typeof resetsAt !== "number" || !Number.isFinite(resetsAt) || resetsAt <= now) continue
    if (next === undefined || resetsAt < next) next = resetsAt
  }
  return next
}
