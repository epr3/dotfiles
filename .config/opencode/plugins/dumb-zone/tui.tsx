/** @jsxImportSource @opentui/solid */
// Dumb Zone footer — an OpenCode v2 CLI plugin that shows where the session
// sits on the context-degradation cliff, in the prompt footer's status row.
//
// The visible contract (docs/adr/2026-08-20-dumb-zone-contract-200k.md) lives
// in zone.ts (pure: classification, meter, labels) and segments.ts (pure: the
// footer runs and the host-shape readers); this file only reads OpenCode state
// and themes the parts.
//
//   dotfiles │ ⎇ main │ ◑ RISKY ██████░░░░ 130k/200k │ cache hit 80%
//
// Host-boundary notes (verified against the installed v2.0.22 release):
// - Slot contributions are removed through normal slot cleanup when the
//   plugin deactivates; this setup still returns a cleanup that stops every
//   subscription this file owns.
// - A session record's token totals are cumulative across turns; the current
//   context occupancy is the newest assistant message's own token record
//   (input + output + reasoning + both cache sides — the same sum OpenCode's
//   own display uses).
// - The nominal window is the active model's advertised `limit.context` from
//   the location's model catalog; a model without one, or a session without
//   usage, leaves the line at the awaiting-context placeholder rather than a
//   fabricated zero.
// - Zone classification is display-only: nothing here triggers compaction or
//   rewrites responses.
import { Plugin } from "@opencode/plugin/tui"
import { For, Show, createMemo, createSignal } from "solid-js"
import { configFromEnv, configFromOptions } from "./zone.ts"
import {
  activeGoPlan,
  applyGoFailure,
  applyGoSuccess,
  nextGoReset,
  type GoCache,
} from "./go-usage.ts"
import {
  catalogWindow,
  footerRuns,
  newestAssistantUsage,
  subscriptionPlans,
  type ModelRef,
  type Run,
  type UsagePlanView,
} from "./segments.ts"

export default Plugin.define({
  id: "dumb-zone",
  setup(context: any) {
    const directory =
      context.location?.directory ?? context.data.location.default()?.directory ?? process.cwd()
    const config = configFromEnv(process.env, configFromOptions(context.options))

    const [version, setVersion] = createSignal(0, { equals: false })
    const bump = () => setVersion((value) => value + 1)

    /**
     * A 1s heartbeat covers the idle case: a resumed or route-opened session
     * must repaint without waiting for a subscribed event, or the row stays
     * blank until the next turn.
     */
    const heartbeat = setInterval(bump, 1_000)

    /** The host location this CLI serves; the session record may refine it. */
    const location = () => context.location ?? context.data.location.default()

    // Go allowance: goCache holds the last accepted reading; paints drop expired windows to — without assuming 0%.
    let goCache: GoCache = {}
    let goResetTimer: ReturnType<typeof setTimeout> | undefined
    let goInFlight = false
    let goRequest = 0
    let goPendingReset = false
    let lastGoFetchAt = 0
    let lastTurnFetchAt = 0
    const GO_TURN_THROTTLE_MS = 60_000
    const GO_DISPLAY_RETRY_MS = 60_000
    const GO_USAGE_URL = "https://opencode.ai/inference/go/v1/usage"
    const GO_INTEGRATION_ID = "opencode-go"
    const GO_TIMEOUT_MS = 4_000
    const goUserAgent = `opencode/${context.app?.channel ?? "unknown"}/${context.app?.version ?? "unknown"}/${context.app?.name ?? "opencode"}`
    // setTimeout's 32-bit signed delay cap; a reset farther out waits for a later refresh.
    const MAX_TIMEOUT_MS = 2_147_483_647

    const clearGoReset = () => {
      if (goResetTimer !== undefined) {
        clearTimeout(goResetTimer)
        goResetTimer = undefined
      }
    }

    /** Arm one refresh for the next known reset instant; never polls. */
    const scheduleGoReset = () => {
      clearGoReset()
      const at = nextGoReset(goCache, Date.now())
      if (at === undefined) return
      const delay = at - Date.now()
      if (!Number.isFinite(delay) || delay > MAX_TIMEOUT_MS) return
      goResetTimer = setTimeout(() => {
        goResetTimer = undefined
        // A timer can wake a few ms early: wait for the instant itself.
        if (at - Date.now() > 0) {
          scheduleGoReset()
          return
        }
        refreshGo("reset")
        bump()
        scheduleGoReset()
      }, Math.max(0, delay))
    }

    /** Sign-out or account switch: clear immediately and ignore old replies. */
    const clearGo = () => {
      goCache = {}
      goRequest++
      goInFlight = false
      goPendingReset = false
      clearGoReset()
      bump()
    }

    /** The active stored OpenCode Go key, resolved through the client credential API. */
    const resolveGoCredential = async (api: any): Promise<{ id: string; key: string } | undefined> => {
      const result = await api.list()
      const entries = Array.isArray(result) ? result : result?.data
      if (!Array.isArray(entries)) return undefined
      for (const entry of entries) {
        if (
          entry?.integrationID === GO_INTEGRATION_ID &&
          entry?.active === true &&
          entry?.value?.type === "key" &&
          typeof entry.value.key === "string" &&
          entry.value.key.length > 0 &&
          typeof entry.id === "string" &&
          entry.id.length > 0
        ) {
          return { id: entry.id, key: entry.value.key }
        }
      }
      return undefined
    }

    const refreshGo = (reason: "display" | "turn" | "reset") => {
      let api: { list?: () => Promise<unknown> } | undefined
      try {
        api = context.client?.credential
      } catch {
        api = undefined
      }
      if (typeof api?.list !== "function") return
      const now = Date.now()
      if (reason === "turn" && now - lastTurnFetchAt < GO_TURN_THROTTLE_MS) return
      if (goInFlight) {
        if (reason === "reset") goPendingReset = true
        return
      }
      goInFlight = true
      lastGoFetchAt = now
      if (reason === "turn") lastTurnFetchAt = now
      const request = ++goRequest
      const isCurrent = () => request === goRequest
      const pending = (async () => {
        const credential = await resolveGoCredential(api)
        if (!credential) throw new Error("No active OpenCode Go credential")
        const response = await fetch(GO_USAGE_URL, {
          headers: {
            Accept: "application/json",
            Authorization: `Bearer ${credential.key}`,
            "User-Agent": goUserAgent,
          },
          signal: AbortSignal.timeout(GO_TIMEOUT_MS),
        })
        if (!response.ok) throw new Error(`OpenCode Go usage request failed: HTTP ${response.status}`)
        const body = await response.json()
        return { credentialId: credential.id, body }
      })()
      pending
        .then(({ credentialId, body }) => {
          if (!isCurrent()) return
          goCache = applyGoSuccess(goCache, credentialId, body, Date.now())
          scheduleGoReset()
          bump()
        })
        .catch(() => {
          if (!isCurrent()) return
          goCache = applyGoFailure(goCache, Date.now())
          scheduleGoReset()
          bump()
        })
        .finally(() => {
          if (!isCurrent()) return
          goInFlight = false
          if (goPendingReset) {
            goPendingReset = false
            refreshGo("reset")
          }
        })
    }

    /** First paint fetches once; a still-missing reading retries on repaint at most once a minute. */
    const refreshGoOnDisplay = () => {
      if (goCache.reading) return
      if (lastGoFetchAt > 0 && Date.now() - lastGoFetchAt < GO_DISPLAY_RETRY_MS) return
      refreshGo("display")
    }

    /** The branch may change during a turn; refresh the host's VCS cache on turn edges. */
    const refreshVcs = () => {
      const loc = location()
      if (!loc) return
      try {
        void Promise.resolve(context.data.location.vcs.sync(loc)).catch(() => {})
      } catch {
        /* no VCS surface at this location: the branch segment stays absent */
      }
    }

    const branchOf = (loc: any): string => {
      try {
        const vcs = context.data.location.vcs.info(loc)
        return String(vcs?.branch?.current ?? "").trim()
      } catch {
        return ""
      }
    }

    /** The active model: the prompt's selection, else the last request's model. */
    const modelRef = (sessionID: string): ModelRef | undefined => {
      try {
        const selection = context.ui.model.current()
        if (selection) return selection
      } catch {
        /* no reactive selection at this host: fall through to the message */
      }
      const usage = newestAssistantUsage(context.data.session.message.list(sessionID))
      return usage?.model
    }

    /** The footer runs for one paint; an empty list leaves the row unclaimed. */
    const buildRuns = (sessionID?: string): Run[] => {
      if (!sessionID) return []
      const found = newestAssistantUsage(context.data.session.message.list(sessionID))
      const usage =
        found && found.usedTokens > 0
          ? (() => {
              const windowTokens = catalogWindow(
                context.data.location.model.list(location()) ?? [],
                modelRef(sessionID),
              )
              return windowTokens !== undefined
                ? { usedTokens: found.usedTokens, windowTokens }
                : undefined
            })()
          : undefined
      return footerRuns(
        { directory, branch: branchOf(location()) },
        usage,
        config,
        found?.cacheHitPercent,
      )
    }

    /** One run's color: the resolved theme token for its role. */
    const tokenFor = (run: Run): string | undefined => {
      try {
        const theme = context.theme
        if (run.tone === "muted") return theme?.text?.muted
        if (run.tone === "success") return theme?.text?.feedback?.success?.base
        if (run.tone === "warning") return theme?.text?.feedback?.warning?.base
        if (run.tone === "error") return theme?.text?.feedback?.error?.base
      } catch {
        /* a theme without these tokens draws the default foreground */
      }
      return undefined
    }

    const currentSession = (): string | undefined => {
      const route = context.ui.router.current()
      return route.type === "session" ? route.sessionID : undefined
    }

    const lines = createMemo<Run[]>(() => {
      version()
      try {
        return buildRuns(currentSession())
      } catch (error) {
        console.warn("[dumb-zone] could not build the footer; drawing nothing this paint", error)
        return []
      }
    })

    const mutedInk = () => tokenFor({ text: "", tone: "muted" })

    // Plus stays unavailable; Go renders activeGoPlan at paint time, marking failures ~ until the ten-minute grace ends.
    const subscription = createMemo<UsagePlanView[]>(() => {
      version()
      const now = Date.now()
      return subscriptionPlans({ go: activeGoPlan(goCache, now) }, now)
    })

    context.ui.slot({
      append: "prompt.footer.status",
      render: () => {
        refreshGoOnDisplay()
        return (
          <Show when={lines().length > 0}>
            <box flexDirection="column" flexShrink={1} minWidth={0}>
              <text wrapMode="none">
                <For each={lines()}>
                  {(run: Run) => <span style={{ fg: tokenFor(run) }}>{run.text}</span>}
                </For>
              </text>
              <box flexDirection="row" flexWrap="wrap" columnGap={1}>
                <For each={subscription()}>
                  {(plan) => (
                    <box flexDirection="row" flexShrink={1} minWidth={0} columnGap={1}>
                      <text wrapMode="none" flexShrink={0}>
                        <Show when={plan.prefix}>
                          <span style={{ fg: mutedInk() }}>{plan.prefix}</span>
                        </Show>
                        <span style={{ fg: mutedInk() }}>{plan.name}</span>
                      </text>
                      <box flexDirection="row" flexWrap="wrap" flexShrink={1} minWidth={0} columnGap={2}>
                        <For each={plan.windows}>
                          {(w) => (
                            <text wrapMode="word">
                              <span style={{ fg: mutedInk() }}>{`${w.label} `}</span>
                              <span>{w.percent}</span>
                              <Show when={w.countdown}>
                                <span style={{ fg: mutedInk() }}>{` ↻${w.countdown}`}</span>
                              </Show>
                            </text>
                          )}
                        </For>
                      </box>
                    </box>
                  )}
                </For>
              </box>
            </box>
          </Show>
        )
      },
    })

    /** A turn edge can change the branch and Go usage; refresh both, then repaint. */
    const onTurnEdge = () => {
      refreshVcs()
      refreshGo("turn")
      bump()
    }

    const stops = [
      context.data.on("session.step.ended", bump),
      context.data.on("session.execution.started", bump),
      context.data.on("session.execution.succeeded", onTurnEdge),
      context.data.on("session.execution.failed", onTurnEdge),
      context.data.on("session.execution.interrupted", onTurnEdge),
      context.data.on("session.idle", bump),
      context.data.on("session.model.selected", bump),
      context.data.on("session.compaction.ended", bump),
      context.data.on("credential.switched", (event: any) => {
        if (event?.data?.integrationID !== GO_INTEGRATION_ID) return
        clearGo()
      }),
    ]

    return () => {
      clearInterval(heartbeat)
      clearGoReset()
      goRequest++
      goPendingReset = false
      for (const stop of stops) stop()
    }
  },
})
