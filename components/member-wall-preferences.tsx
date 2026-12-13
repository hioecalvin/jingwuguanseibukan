"use client";
import {useEffect,useId,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseWallPreferences,type WallPreferences} from "@/lib/wall-preferences";

export default function MemberWallPreferences(){
 const client=useMemo(()=>createClient(),[]),inputId=useId();
 const [saved,setSaved]=useState<WallPreferences|null>(null),[checked,setChecked]=useState(false);
 const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false),[uncertain,setUncertain]=useState(false);
 const [error,setError]=useState(""),[message,setMessage]=useState(""),[reload,setReload]=useState(0);
 const sequence=useRef(0),sending=useRef(false);
 useEffect(()=>{
  const request=++sequence.current;setLoading(true);setError("");setMessage("");setSaved(null);
  void(async()=>{
   try{const result=await client.rpc("get_my_wall_preferences");if(request!==sequence.current)return;if(result.error)throw new Error("Unavailable");const next=parseWallPreferences(result.data);setSaved(next);setChecked(next.birthday_enabled);setUncertain(false);}
   catch{if(request===sequence.current)setError("Celebration settings could not be loaded.");}
   finally{if(request===sequence.current)setLoading(false);}
  })();
  return ()=>{sequence.current=request+1;};
 },[client,reload]);
 async function save(){
  if(!saved||sending.current||uncertain)return;
  sending.current=true;setBusy(true);setError("");setMessage("");const request=sequence.current;
  try{
   const result=await client.rpc("save_my_wall_preferences",{enable_birthday:checked,expected_version:saved.version});
   if(request!==sequence.current)return;
   if(result.error)throw new Error("Unconfirmed");
   const next=parseWallPreferences(result.data);setSaved(next);setChecked(next.birthday_enabled);setMessage("Celebration preference saved.");
  }catch{if(request===sequence.current){setUncertain(true);setError("Could not confirm the change. Reload settings to check the saved preference before trying again.");}}
  finally{sending.current=false;if(request===sequence.current)setBusy(false);}
 }
 return <section aria-label="Celebration preferences" aria-busy={loading} className="mt-6 rounded-xl border border-neutral-700 p-4">
  <h2 className="font-semibold">Birthday celebrations</h2>
  <p className="mt-2 text-sm text-neutral-400">Choose whether your birthday may be celebrated on the community walls and Home Feed. Posts use only the day and month, never your birth year or age.</p>
  {loading&&<p role="status" className="mt-3">Loading settings…</p>}
  {!loading&&saved&&<div className="mt-3 space-y-3">
   <label htmlFor={inputId} className="flex min-h-11 items-center gap-3"><input id={inputId} type="checkbox" checked={checked} disabled={busy||uncertain||(!saved.can_enable_birthday&&!checked)} onChange={event=>{setChecked(event.target.checked);setMessage("");}}/>Allow my birthday celebration</label>
   {!saved.can_enable_birthday&&<p className="text-sm text-neutral-400">This setting requires an active class membership and an eligible registered birth date. Celebrations for minors remain off until guardian approval is supported.</p>}
   {saved.birthday_enabled&&!saved.effective_birthday&&<p className="text-sm text-amber-200">Your saved preference is paused because your eligibility or registered birth date changed. {saved.can_enable_birthday?"Save again to confirm your preference for the updated birth date, or turn it off here.":"You can turn it off here."}</p>}
   <p className="text-sm text-neutral-400">Turning this off stops future birthday celebrations. It does not change your registered birth date or email preferences.</p>
   <button type="button" className="rounded border px-3 py-2 text-sm" disabled={busy||uncertain||(checked===saved.birthday_enabled&&!(checked&&!saved.effective_birthday&&saved.can_enable_birthday))} onClick={()=>void save()}>{busy?"Saving…":"Save celebration preference"}</button>
  </div>}
  {error&&<p role="alert" className="mt-3 text-sm">{error}</p>}
  {message&&<p role="status" className="mt-3 text-sm">{message}</p>}
  {!loading&&<button type="button" disabled={busy} className="mt-3 rounded border px-3 py-2 text-sm" onClick={()=>setReload(value=>value+1)}>Reload settings</button>}
 </section>;
}
