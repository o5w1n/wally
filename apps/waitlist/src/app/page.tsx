import { DayScene } from "@/components/day-scene";
import { HeroScene } from "@/components/hero-scene";
import { JoinPill } from "@/components/join-pill";
import { JoinScene } from "@/components/join-scene";
import { ReadScene } from "@/components/read-scene";
import { SecretScene } from "@/components/secret-scene";
import { WallyStage } from "@/wally/wally-stage";

export default function Home() {
  return (
    <>
      <WallyStage />
      <JoinPill />
      <main>
        <HeroScene />
        <ReadScene />
        <DayScene />
        <SecretScene />
        <JoinScene />
      </main>
    </>
  );
}
