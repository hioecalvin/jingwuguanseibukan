"use client";
import {useEffect,useId,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseWallEmailPreference,type WallEmailPreference} from "@/lib/wall-email-preferences";

export default function MemberWallEmailPreferences(){
 const client=useMemo(()=>createClient(),[]),inputId=useId();
 const [saved,setSaved]=useState<WallEmailPreference|null>(null),[checked,setChecked]=useState(false);
 const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false),[uncertain,setUncertain]=useState(false);
 const [error,setError]=useState(""),[message,setMessage]=useState(""),[reload,setReload]=useState(0);
 const sequence=useRef(0),sending=useRef(false);
 useEffect(()=>{
  const request=++sequence.current;setLoading(true);setError("");setMessage("");setSaved(null);
  void(async()=>{
   try{const result=await client.rpc("get_my_wall_email_preference");if(request!==sequence.current)return;if(result.error)throw new Error("Unavailable");const next=parseWallEmailPreference(result.data);setSaved(next);setChecked(next.enabled);setUncertain(false);}
   catch{if(request===sequence.current)setError("Wall email settings could not be loaded.");}
   finally{if(request===sequence.current)setLoading(false);}
  })();
  return ()=>{sequence.current=request+1;};
 },[client,reload]);
 async function save(){
  if(!saved||sending.current||uncertain)return;
  sending.current=true;setBusy(true);setError("");setMessage("");const request=sequence.current;
  try{
   const result=await client.rpc("save_my_wall_email_preference",{enable_email:checked,expected_version:saved.version});
   if(request!==sequence.current)return;
   if(result.error)throw new Error("Unconfirmed");
   const next=parseWallEmailPreference(result.data);setSaved(next);setChecked(next.enabled);setMessage("Email preference saved. Wall email delivery is not yet enabled.");
  }catch{if(request===sequence.current){setUncertain(true);setError("Could not confirm the change. Reload settings to check your saved choice before trying again.");}}
  finally{sending.current=false;if(request===sequence.current)setBusy(false);}
 }
 return <details className="mt-4 rounded-xl border border-neutral-700 p-4">
  <summary className="cursor-pointer font-semibold">Wall email notifications</summary>
  <section aria-label="Wall email preferences" aria-busy={loading} className="mt-3 space-y-3">
   <p className="text-sm text-neutral-400">Choose whether to receive wall activity emails at your verified account address. This does not change birthday celebrations or account-security emails.</p>
   <p className="text-sm text-amber-200">Wall email delivery is not yet enabled. You can save your preference now.</p>
   {loading&&<p role="status">Loading settings…</p>}
   {!loading&&saved&&<>
    <label htmlFor={inputId} className="flex min-h-11 items-center gap-3"><input id={inputId} type="checkbox" checked={checked} disabled={busy||uncertain||(!saved.can_enable&&!checked)} onChange={event=>{setChecked(event.target.checked);setMessage("");}}/>Allow wall activity emails</label>
    {!saved.can_enable&&<p className="text-sm text-neutral-400">Verify your current account email before turning this on. An existing choice can still be turned off.</p>}
    {saved.enabled&&!saved.effective&&<p className="text-sm text-amber-200">Your saved choice is paused because your account or verified email changed. {saved.can_enable?"Save again to confirm your choice for the current address, or turn it off.":"You can turn it off here."}</p>}
    <button type="button" className="rounded border px-3 py-2 text-sm" disabled={busy||uncertain||(checked===saved.enabled&&!(checked&&!saved.effective&&saved.can_enable))} onClick={()=>void save()}>{busy?"Saving…":"Save email preference"}</button>
   </>}
   {error&&<p role="alert" className="text-sm">{error}</p>}
   {message&&<p role="status" className="text-sm">{message}</p>}
   {!loading&&<button type="button" disabled={busy} className="rounded border px-3 py-2 text-sm" onClick={()=>setReload(value=>value+1)}>Reload email settings</button>}
  </section>
 </details>;
}
