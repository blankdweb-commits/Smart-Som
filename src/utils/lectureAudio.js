// Live Lecture audio provider interface (Phase 4).
//
// The classroom UI talks ONLY to this module, so the provider can be swapped
// without rebuilding the room. Today there is no Cloudflare RealtimeKit
// credential configured, so the active provider is the NULL provider: every
// method reports honestly that audio is unavailable, and the UI disables
// Go Live with a clear explanation instead of simulating a session.
//
// To enable real audio:
//   1. Set CLOUDFLARE_RTK_APP_ID + CLOUDFLARE_RTK_API_SECRET (server env) and
//      VITE_CLOUDFLARE_RTK_APP_ID (client env).
//   2. Implement RealtimeKitProvider below against @cloudflare/realtimekit
//      (lecturer publish / student subscribe / stage publish-only).
//   3. Wire recording -> R2 (signed replay URLs) + transcription (Workers AI)
//      writing note_transcript_lines overlays via lecture_transcript_correct.

const RTK_APP_ID = import.meta.env.VITE_CLOUDFLARE_RTK_APP_ID || '';

export const audioConfigured = () => false;

export const audioStatus = () => ({
  configured: false,
  provider: 'none',
  reason: RTK_APP_ID
    ? 'RealtimeKit app id is set but no server provider is deployed yet.'
    : 'Live audio is not configured yet (Cloudflare RealtimeKit credentials missing). Classroom, chat, stage, polls, quizzes and notes work without it.',
});

class NullProvider {
  async preflight() {
    return { ok: false, reason: audioStatus().reason };
  }
  async start() {
    return { ok: false, reason: audioStatus().reason };
  }
  async stop() {}
  async setMuted() {}
  async setStagePublishing() {}
}

let provider = new NullProvider();

export const getLectureAudio = () => provider;

export const preflightAudio = () => provider.preflight();

export const startLectureAudio = (opts) => provider.start(opts);

export const stopLectureAudio = () => provider.stop();
