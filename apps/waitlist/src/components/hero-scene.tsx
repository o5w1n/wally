import { WallyFlat } from "@/wally/wally-flat";
import { AccraClock } from "./accra-clock";
import { Logo } from "./logo";

export function HeroScene() {
  return (
    <section data-scene="hero" className="relative h-svh min-h-[34rem] overflow-clip bg-green text-blush">
      <div data-wally className="wally-spot spot-hero">
        <WallyFlat className="wally-flat" />
      </div>
      <div className="above-wally flex h-full flex-col px-5 pt-5 md:px-10 md:pt-7">
        <header className="flex items-start justify-between gap-6">
          <Logo className="h-14 w-auto shrink-0 md:h-16" />
          <AccraClock />
        </header>
        <h1 className="display hero-title mt-[5svh]" aria-label="Wally knows where your money went">
          <span className="min-[900px]:hidden">Wally knows</span>
          <span className="min-[900px]:hidden">where your</span>
          <span className="min-[900px]:hidden">money went</span>
          <span className="max-[899px]:hidden">Wally knows where</span>
          <span className="max-[899px]:hidden">your money went</span>
        </h1>
        <div className="mt-[2.5svh] max-w-[25rem] min-[900px]:mt-auto min-[900px]:max-w-[17.5rem] min-[900px]:pb-10">
          <p className="text-[1.0625rem]">
            He reads the MTN MoMo messages on your Android phone and works out what&rsquo;s safe to spend today.
          </p>
          <a
            href="#join"
            className="mt-5 inline-flex min-h-13 items-center rounded-full bg-blush px-7 text-lg font-bold text-night transition-transform active:scale-95"
          >
            Join the waitlist
          </a>
        </div>
      </div>
    </section>
  );
}
