import { notFound } from "next/navigation";
import ClassAboutPage from "@/components/class-about-page";
import { classIdPattern } from "@/lib/class-learning";
export default async function Page({params}:{params:Promise<{classId:string}>}) {
 if (process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED !== "true") notFound();
 const {classId}=await params;
 if (!classIdPattern.test(classId)) notFound();
 return <ClassAboutPage key={classId} classId={classId} enroll/>;
}