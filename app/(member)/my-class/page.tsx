import {notFound} from "next/navigation";
import ClassCatalog from "@/components/class-catalog";
export default function Page(){
 if(process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED!=="true")notFound();
 return <ClassCatalog enrolledOnly/>;
}