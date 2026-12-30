export type Progress = {
  path: string
  done: number
  total: number
  now: string | null
  // The open steps the work went past, and the first of them in a few words (0.11.0).
  waiting: number
  waitingHead: string | null
  estimate: number | null
  // The open steps' estimates summed, and how many open steps carry one (0.7.0).
  openEstimate: number
  openEstimated: number
}

// What the session was told about the step under way, so that each line comes once (0.12.0).
export type Said = {
  step: string
  twice: boolean
  machine: boolean
  // The minute of the last line about a step without an estimate.
  bare: number
}

declare module 'claude-code' {
  interface PluginState {
    'plan-progress': {
      planPath: string | null
      progress: Progress | null
      isHidden: boolean
      checkpointAt: string | null
      planSession: string | null
      doneAtLastCommit: number | null
      nowSince: number | null
      waitMs: number
      hostMs: number
      idleFrom: number | null
      openSteps: Array<{ key: string; est: number | null }> | null
      planEst: number
      planWork: number
      behind: string | null
      // No memory cap above this session, in a repo with the standard (0.9.0).
      uncapped: boolean
      median: number | null
      // Tool calls since the last tick; null before the first (0.8.0).
      callsSinceTick: number | null
      said: Said | null
      // The plan's text as the session itself last read, wrote or left it; null before that (0.13.0).
      seen: string | null
      // Somebody else changed it since, so the session has to read it itself (0.13.0).
      isForeign: boolean
      // How far the session has read this text, page after page; null when nothing is half read (0.13.2).
      pages: { text: string; upTo: number } | null
      // The session's commands that name the plan and still run (0.13.0).
      touching: number
      // The last write of the plan failed (0.13.0).
      hasFailed: boolean
      isPlanning: boolean
      // What stood there when plan mode began, or what the owner said no to: not shown again unasked (0.13.0).
      oldText: string | null
      // Tokens at which Claude Code compacts; 0 when it does not, null while unknown (0.13.0).
      compactAt: number | null
      hasNumbers: boolean
    }
  }
}
