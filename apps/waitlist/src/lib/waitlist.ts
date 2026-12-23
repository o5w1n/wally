import "server-only";
import { createHmac } from "node:crypto";
import { z } from "zod";

const Env = z.object({
  SUPABASE_URL: z.url(),
  SUPABASE_PUBLISHABLE_KEY: z.string().min(1),
  WAITLIST_IP_SALT: z.string().min(16),
});

const RpcResult = z.enum(["ok", "rate_limited"]);

export type JoinResult = "ok" | "rate_limited" | "unavailable";

/**
 * Calls the `join_waitlist` database function. The function answers "ok" for new and
 * repeat emails alike, so nobody can use the form to find out who has signed up.
 */
export async function joinWaitlist(email: string, ip: string): Promise<JoinResult> {
  const env = Env.safeParse(process.env);
  if (!env.success) {
    console.error("Waitlist is not configured:", env.error.issues.map((i) => i.path.join(".")).join(", "));
    return "unavailable";
  }
  const { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, WAITLIST_IP_SALT } = env.data;

  try {
    const response = await fetch(new URL("/rest/v1/rpc/join_waitlist", SUPABASE_URL), {
      method: "POST",
      headers: { "content-type": "application/json", apikey: SUPABASE_PUBLISHABLE_KEY },
      body: JSON.stringify({
        p_email: email,
        p_ip_hash: createHmac("sha256", WAITLIST_IP_SALT).update(ip).digest("hex"),
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) {
      console.error("Waitlist insert failed with status", response.status);
      return "unavailable";
    }
    return RpcResult.parse(await response.json());
  } catch (error) {
    console.error("Waitlist request failed:", error instanceof Error ? error.name : "unknown");
    return "unavailable";
  }
}
