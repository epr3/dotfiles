// ChatGPT Plus allowance helpers, parsed from the wham/usage payload Codex itself reads.
// The endpoint is undocumented and unsupported; a 401 (e.g. a token-sharing login) just leaves Plus at the unknown dash.
import { finite, type PlanUsage, type QuotaWindow } from "./segments.ts"
import { applyPlanFailure, applyPlanSuccess, type PlanCache } from "./go-usage.ts"

export type { PlanCache } from "./go-usage.ts"
export { activePlan, applyPlanFailure, nextReset } from "./go-usage.ts"

const FIVE_HOUR_SECONDS = 18_000
const WEEKLY_SECONDS = 604_800

function readWindow(value: unknown, now: number): QuotaWindow | undefined {
  if (!value || typeof value !== "object") return undefined
  const raw = value as { used_percent?: unknown; reset_at?: unknown; reset_after_seconds?: unknown }
  // used_percent can exceed 100 when the allowance is exhausted; clamp for display instead of dropping the reading.
  const percent = finite(raw.used_percent) ? Math.min(100, Math.max(0, raw.used_percent)) : undefined
  const resetsAt = finite(raw.reset_at)
    ? raw.reset_at * 1000
    : finite(raw.reset_after_seconds)
      ? now + raw.reset_after_seconds * 1000
      : undefined
  if (percent === undefined && resetsAt === undefined) return undefined
  return { percent, resetsAt }
}

/** Windows are identified by duration (plus/minus 5%), never by primary/secondary position: Pro plans have no five-hour window. */
function slotFor(seconds: unknown): "fiveHour" | "weekly" | undefined {
  if (!finite(seconds)) return undefined
  if (Math.abs(seconds - FIVE_HOUR_SECONDS) <= FIVE_HOUR_SECONDS * 0.05) return "fiveHour"
  if (Math.abs(seconds - WEEKLY_SECONDS) <= WEEKLY_SECONDS * 0.05) return "weekly"
  return undefined
}

/** Map the wham/usage rate_limit windows onto the five-hour and weekly slots. */
export function parsePlusResponse(output: unknown, now: number): PlanUsage | undefined {
  const rate = (output as { rate_limit?: unknown } | null | undefined)?.rate_limit
  if (!rate || typeof rate !== "object") return undefined
  const raw = rate as { primary_window?: unknown; secondary_window?: unknown }
  const plan: PlanUsage = {}
  for (const candidate of [raw.primary_window, raw.secondary_window]) {
    if (!candidate || typeof candidate !== "object") continue
    const slot = slotFor((candidate as { limit_window_seconds?: unknown }).limit_window_seconds)
    if (!slot || plan[slot]) continue
    plan[slot] = readWindow(candidate, now)
  }
  if (!plan.fiveHour && !plan.weekly) return undefined
  return plan
}

/** A success from a new account replaces the reading outright; identity is the account id when known, else the credential id. */
export function applyPlusSuccess(cache: PlanCache, credentialId: string, output: unknown, now: number): PlanCache {
  const plan = parsePlusResponse(output, now)
  if (!plan) return {}
  return applyPlanSuccess(cache, credentialId, plan, now)
}
