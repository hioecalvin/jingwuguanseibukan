"use client";
import {useEffect,useMemo,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseEnrolledClasses,type EnrolledClass} from "@/lib/my-class";
export function useMyClasses(enabled=true){
 const client=useMemo(()=>createClient(),[]),[classes,setClasses]=useState<EnrolledClass[]|null>(null),[error,setError]=useState(""),[attempt,setAttempt]=useState(0);
 useEffect(()=>{if(!enabled)return;let disposed=false;setClasses(null);setError("");void (async()=>{try{const {data,error}=await client.rpc("get_my_enrolled_classes");if(disposed)return;if(error)throw Error("Unavailable");setClasses(parseEnrolledClasses(data));}catch{if(!disposed)setError("Your classes could not be loaded.");}})();return()=>{disposed=true;};},[client,enabled,attempt]);
 return {classes,error,retry:()=>setAttempt(v=>v+1)};
}
