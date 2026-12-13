import Link from "next/link";
import ClassLogo from "@/components/class-logo";

export default function MartialArtLink({ id, name }: { id: string; name: string }) {
  return <Link href={`/my-class/${encodeURIComponent(id)}/about`} className="inline-flex min-h-11 items-center gap-2 text-sm text-sky-300 underline">
    <ClassLogo name={name} compact /><span>{name}</span>
  </Link>;
}
