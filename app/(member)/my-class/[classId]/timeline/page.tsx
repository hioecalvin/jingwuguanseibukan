import { notFound } from "next/navigation";
import ClassTimeline from "@/components/class-timeline";
import { classIdPattern } from "@/lib/class-learning";
export default async function Page({params}:{params:Promise<{classId:string}>}) {
 if (process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED !== "true") notFound();
 const {classId}=await params;
 if (!classIdPattern.test(classId)) notFound();
 return <ClassTimeline key={classId} classId={classId}/>;
}