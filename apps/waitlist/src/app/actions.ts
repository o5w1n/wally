"use server";

import { headers } from "next/headers";
import { z } from "zod";
import { joinWaitlist } from "@/lib/waitlist";

const Email = z.string().trim().toLowerCase().max(254).pipe(z.email());

export type JoinState =
  | { status: "idle" }
  | { status: "joined"; email: string }
  | { status: "error"; field: boolean; message: string };

export async function join(_previous: JoinState, form: FormData): Promise<JoinState> {
  const typed = String(form.get("email") ?? "").slice(0, 254);
  const email = Email.safeParse(typed);
  if (!email.success) {
    return {
      status: "error",
      field: true,
      message: "That email doesn't look complete. It should look like ama@gmail.com.",
    };
  }

  const ip = (await headers()).get("x-forwarded-for")?.split(",")[0].trim() || "unknown";
  // Bots fill every field. If a browser ever autofills the hidden one, that person still has to see it didn't save.
  const result = form.get("website") ? "unavailable" : await joinWaitlist(email.data, ip);

  if (result === "ok") return { status: "joined", email: email.data };
  return {
    status: "error",
    field: false,
    message:
      result === "rate_limited"
        ? "Too many sign-ups from this connection. Try again in an hour."
        : "Your email wasn't saved because the waitlist can't be reached. Try again in a few minutes.",
  };
}
