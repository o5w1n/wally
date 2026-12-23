import "server-only";
import { z } from "zod";

const Env = z.object({ RESEND_API_KEY: z.string().trim().min(1) });
const ResendError = z.object({ name: z.string().regex(/^[a-z_]{1,60}$/) });

const HOUR = 60 * 60 * 1000;
// Mobile networks put many people behind one address, so the limit is generous.
const LIMIT = 20;
const attempts = new Map<string, number[]>();

export type JoinResult = "ok" | "rate_limited" | "unavailable";

/** Counted in memory, so each running copy of the site keeps its own count and a restart clears it. */
function overLimit(ip: string): boolean {
  const cutoff = Date.now() - HOUR;
  for (const [key, times] of attempts) {
    const recent = times.filter((time) => time > cutoff);
    if (recent.length) attempts.set(key, recent);
    else attempts.delete(key);
  }
  const mine = attempts.get(ip) ?? [];
  if (mine.length >= LIMIT) return true;
  attempts.set(ip, [...mine, Date.now()]);
  return false;
}

/**
 * Adds the email to the contacts in Resend. Resend treats a repeat email as an update, so the
 * answer is the same for new and repeat emails and nobody can use the form to find out who joined.
 */
export async function joinWaitlist(email: string, ip: string): Promise<JoinResult> {
  const env = Env.safeParse(process.env);
  if (!env.success) {
    console.error("Waitlist is not configured: set RESEND_API_KEY");
    return "unavailable";
  }
  if (overLimit(ip)) return "rate_limited";

  try {
    const response = await fetch("https://api.resend.com/contacts", {
      method: "POST",
      headers: {
        authorization: `Bearer ${env.data.RESEND_API_KEY}`,
        "content-type": "application/json",
        // Resend turns away direct requests that have no user agent.
        "user-agent": "waitlist/1.0",
      },
      // `unsubscribed` is left out: sending false would re-subscribe someone who had opted out.
      body: JSON.stringify({ email }),
      signal: AbortSignal.timeout(8000),
    });
    if (response.ok) return "ok";
    // The name is a fixed code such as restricted_api_key. The message isn't logged, as it could repeat the email.
    const error = ResendError.safeParse(await response.json().catch(() => null));
    console.error("Resend refused the sign-up:", response.status, error.success ? error.data.name : "");
    return "unavailable";
  } catch (error) {
    console.error("Waitlist request failed:", error instanceof Error ? error.name : "unknown");
    return "unavailable";
  }
}
