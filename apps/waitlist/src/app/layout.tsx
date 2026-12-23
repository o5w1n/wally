import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";

const anybody = localFont({
  src: "../fonts/anybody.woff2",
  variable: "--font-anybody",
  weight: "600 900",
  declarations: [{ prop: "font-stretch", value: "60% 150%" }],
});
const anybodyCedi = localFont({
  src: "../fonts/anybody-cedi.woff2",
  variable: "--font-anybody-cedi",
  weight: "600 900",
  preload: false,
  adjustFontFallback: false,
  declarations: [
    { prop: "font-stretch", value: "60% 150%" },
    { prop: "unicode-range", value: "U+20B5" },
  ],
});
const montserrat = localFont({
  src: "../fonts/montserrat.woff2",
  variable: "--font-montserrat",
  weight: "400 800",
});
const montserratCedi = localFont({
  src: "../fonts/montserrat-cedi.woff2",
  variable: "--font-montserrat-cedi",
  weight: "400 800",
  preload: false,
  adjustFontFallback: false,
  declarations: [{ prop: "unicode-range", value: "U+20B5" }],
});

const title = "Wally knows where your money went";
const description =
  "A spending tracker for MTN MoMo. Wally reads the MoMo messages on your Android phone and works out what's safe to spend today, with no internet access. Join the waitlist.";

export const metadata: Metadata = {
  title,
  description,
  openGraph: { title, description, type: "website", siteName: "Wally" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0a5749" };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html
      lang="en-GH"
      data-scroll-behavior="smooth"
      className={`${anybody.variable} ${anybodyCedi.variable} ${montserrat.variable} ${montserratCedi.variable}`}
    >
      <body>{children}</body>
    </html>
  );
}
