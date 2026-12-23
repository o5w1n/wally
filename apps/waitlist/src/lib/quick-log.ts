import { parsePesewas } from "./money";

/** A small port of the app's offline quick-log parser (packages/wally_parser). */
const LEXICON: Record<string, string> = {
  food: "Food & Market",
  groceries: "Food & Market",
  waakye: "Food & Market",
  gob3: "Food & Market",
  jollof: "Food & Market",
  fufu: "Food & Market",
  banku: "Food & Market",
  kenkey: "Food & Market",
  market: "Food & Market",
  transport: "Transport & Fuel",
  trotro: "Transport & Fuel",
  bolt: "Transport & Fuel",
  uber: "Transport & Fuel",
  yango: "Transport & Fuel",
  taxi: "Transport & Fuel",
  fuel: "Transport & Fuel",
  electricity: "Utilities & Bills",
  ecg: "Utilities & Bills",
  gwcl: "Utilities & Bills",
  prepaid: "Utilities & Bills",
  airtime: "Airtime & Data",
  bundle: "Airtime & Data",
  data: "Airtime & Data",
  medicine: "Health & Pharmacy",
  hospital: "Health & Pharmacy",
  pharmacy: "Health & Pharmacy",
  gift: "Family & Gifts",
  rent: "Rent & Housing",
};

const INFLOW = new Set(["received", "salary", "freelance"]);
const CURRENCY = /^(?:GHS|GH₵|GHC)$/i;

export interface QuickLog {
  pesewas: number;
  note: string;
  /** Null when the words don't say. The app then starts from Food & Market. */
  category: string | null;
  inflow: boolean;
}

export function parseQuickLog(input: string): QuickLog | null {
  const tokens = input.trim().split(/\s+/).filter(Boolean);
  const words: string[] = [];
  let pesewas: number | null = null;

  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i].replace(/^[(!?;:]+|[),.!?;:]+$/g, "");
    const joined = CURRENCY.test(token) && tokens[i + 1] ? `${token} ${tokens[i + 1]}` : token;
    const amount: number | null = pesewas === null ? parsePesewas(joined) : null;
    if (amount !== null) {
      pesewas = amount;
      if (joined !== token) i++;
    } else {
      words.push(tokens[i]);
    }
  }
  if (!pesewas) return null;

  const plain = words.map((w) => w.toLowerCase().replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, ""));
  return {
    pesewas,
    note: words.join(" "),
    category: plain.map((w) => LEXICON[w]).find(Boolean) ?? null,
    inflow: plain.some((w) => INFLOW.has(w)),
  };
}
