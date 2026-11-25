import Image from "next/image";

const classLogos: Record<string, string> = {
  aikido: "aikido",
  karate: "karate",
  taijiquan: "taijiquan",
  xingyiquan: "xingyiquan",
  kungfukids: "kungfu-kids",
};

/** Decorative logo beside a visible class name; retain the full artwork. */
export default function ClassLogo({ name, compact = false }: { name: string; compact?: boolean }) {
  const logo = classLogos[name.toLowerCase().replace(/[\s-]+/g, "")];
  return <Image
    src={logo ? `/logos/classes/${logo}.png` : "/logos/organization/logo-js.png"}
    alt=""
    width={compact ? 32 : 48}
    height={compact ? 32 : 48}
    className={`${compact ? "h-8 w-8" : "h-12 w-12"} shrink-0 rounded-full bg-white object-contain`}
  />;
}
