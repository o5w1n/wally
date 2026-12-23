import Link from "next/link";

const LINK = "inline-flex min-h-11 items-center underline underline-offset-4 hover:text-white";

export function SiteLinks() {
  return (
    <nav aria-label="Privacy" className="flex flex-wrap gap-x-8 font-semibold">
      <Link href="/privacy" className={LINK}>
        Privacy policy
      </Link>
      <Link href="/privacy#remove" className={LINK}>
        Remove my email
      </Link>
      <a href="https://dpc.gov.gh" className={LINK}>
        Data Protection Commission, Ghana
      </a>
    </nav>
  );
}
