/** Money is whole pesewas, parsed as text and never as a float, the same as in the app. */
const PREFIX = /^(?:GHS|GH₵|GHC)\s*/i;
const PLAIN = /^\d{1,9}(?:\.\d{1,2})?$/;
const GROUPED = /^\d{1,3}(?:,\d{3}){1,2}(?:\.\d{1,2})?$/;

export function parsePesewas(raw: string): number | null {
  const text = raw.trim().replace(PREFIX, "");
  if (!PLAIN.test(text) && !GROUPED.test(text)) return null;
  const [whole, fraction = ""] = text.replaceAll(",", "").split(".");
  return Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
}

export function formatCedis(pesewas: number): string {
  const abs = Math.abs(pesewas);
  const whole = Math.floor(abs / 100).toLocaleString("en-GB");
  return `${pesewas < 0 ? "−" : ""}GH₵${whole}.${String(abs % 100).padStart(2, "0")}`;
}
