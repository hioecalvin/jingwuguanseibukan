import Link from "next/link";

/** `enrolled` is supplied only after an authenticated membership check. */
export default function MartialArtAboutActions({ classId, enrolled, enrollmentAvailable }: {
  classId: string;
  enrolled: boolean;
  enrollmentAvailable: boolean;
}) {
  const base = `/my-class/${encodeURIComponent(classId)}`;
  return <footer className="mt-6 border-t border-neutral-800 pt-4" aria-label="Class actions">
    {enrolled ? <div className="flex flex-wrap gap-3">
      <Link href={`${base}/dictionary`} className="inline-flex min-h-11 items-center rounded-lg border border-sky-500 px-4 text-sky-300">Dictionary</Link>
      <Link href={`${base}/timeline`} className="inline-flex min-h-11 items-center rounded-lg border border-sky-500 px-4 text-sky-300">Class Wall</Link>
    </div> : enrollmentAvailable ? <Link href={`${base}/enroll`} className="inline-flex min-h-11 items-center rounded-lg bg-sky-500 px-4 font-medium text-black">Enroll in Class</Link>
      : <p className="text-sm text-neutral-400">Enrollment is currently unavailable for this class.</p>}
  </footer>;
}
