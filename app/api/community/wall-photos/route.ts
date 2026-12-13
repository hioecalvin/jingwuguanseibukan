import {createHash} from "node:crypto";
import {NextResponse} from "next/server";
import {configuredApplicationOrigin} from "@/lib/application-origin";
import {normalizeWallPostPhoto,readWallPostPhoto} from "@/lib/wall-post-photo";
import {consumeDurableRateLimit} from "@/lib/security/durable-rate-limit";
import {createClient} from "@/lib/supabase/server";
import {createAdminClient} from "@/lib/supabase/admin";

export const runtime="nodejs";
const headers={"Cache-Control":"private, no-store",Vary:"Cookie","Cross-Origin-Resource-Policy":"same-origin","X-Content-Type-Options":"nosniff"};
const reply=(error:string,status:number)=>NextResponse.json({error},{status,headers});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const objectPattern=/^[0-9a-f-]{36}\/[0-9a-f-]{36}\/[0-9a-f]{64}\.jpg$/;
const hash=(bytes:Buffer)=>createHash("sha256").update(bytes).digest("hex");
const enabled=()=>process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED==="true";

export async function POST(request:Request){
 if(!enabled()||process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED!=="true")return reply("Not available.",404);
 try{
  if(request.headers.get("origin")!==configuredApplicationOrigin())return reply("Invalid request origin.",403);
  const requestId=request.headers.get("x-wall-request-id"),scopeHeader=request.headers.get("x-wall-scopes");
  if(!requestId||!uuid.test(requestId)||!scopeHeader||scopeHeader.length>4096)return reply("Invalid photo request.",400);
  let scopes:unknown;try{scopes=JSON.parse(scopeHeader);}catch{return reply("Invalid photo request.",400);}
  if(!Array.isArray(scopes)||scopes.length<1||scopes.length>20||scopes.some(s=>!s||typeof s!=="object"||Object.keys(s).sort().join(",")!=="classId,dojoId"||!uuid.test(s.classId)||!uuid.test(s.dojoId)))return reply("Invalid photo request.",400);
  if(!["image/jpeg","image/png","image/webp"].includes(request.headers.get("content-type")?.split(";")[0].trim()??""))return reply("Choose a JPG, PNG or WebP photo.",415);
  const client=await createClient();const {data:{user},error}=await client.auth.getUser();
  if(error||!user)return reply("Please sign in again.",401);
  const context=await client.rpc("get_wall_publishing_context");
  if(context.error||context.data?.canPublish!==true||!Array.isArray(context.data.allowedScopes)
    ||scopes.some(s=>!context.data.allowedScopes.some((allowed:{classId:string;dojoId:string})=>allowed.classId===s.classId&&allowed.dojoId===s.dojoId)))return reply("Publishing is unavailable for these dojos.",403);
  const limit=await consumeDurableRateLimit({bucket:"wall-photo-upload",subject:user.id,limit:30,windowSeconds:3600});
  if(!limit.allowed)return reply("Too many photo uploads. Please try again later.",429);
  let bytes:Buffer;try{bytes=await normalizeWallPostPhoto(await readWallPostPhoto(request));}catch{return reply("Use a valid JPG, PNG or WebP photo, at least 300 × 200 pixels and up to 4 MB.",400);}
  const digest=hash(bytes),objectPath=`${user.id}/${requestId}/${digest}.jpg`;
  // The database serializes draft capacity with publication. Reservations remain
  // charged after unknown upload outcomes; an exact retry reuses the same path.
  const reservation=await client.rpc("reserve_wall_photo_upload",{request_id:requestId,content_sha256:digest,byte_size:bytes.length,selected_scopes:scopes});
  if(reservation.error||reservation.data!==objectPath)return reply("This draft cannot accept the photo. Refresh before retrying.",409);
  const storage=createAdminClient().storage.from("wall-post-photos");
  const uploaded=await storage.upload(objectPath,bytes,{contentType:"image/jpeg",cacheControl:"0",upsert:false});
  if(uploaded.error){
   // A lost upload response or exact retry may encounter an existing immutable object.
   // Reconcile exact bytes, never overwrite or delete after an ambiguous response.
   const existing=await storage.download(objectPath);
   if(existing.error||!existing.data||existing.data.size!==bytes.length||hash(Buffer.from(await existing.data.arrayBuffer()))!==hash(bytes))return reply("The photo upload could not be confirmed.",503);
  }
  return NextResponse.json({object_path:objectPath},{headers});
 }catch{return reply("Photo upload is temporarily unavailable.",503);}
}

export async function GET(request:Request){
 if(!enabled())return reply("Not available.",404);
 try{
  const url=new URL(request.url),post=url.searchParams.get("post"),position=url.searchParams.get("photo");
  if(!post||!uuid.test(post)||!position||!/^[1-6]$/.test(position))return reply("Photo unavailable.",404);
  const client=await createClient();const {data:{user},error}=await client.auth.getUser();if(error||!user)return reply("Please sign in again.",401);
  const result=await client.rpc("get_wall_photo_path",{target_post:post,photo_position:Number(position)});
  if(result.error||typeof result.data!=="string"||!objectPattern.test(result.data))return reply("Photo unavailable.",404);
  const file=await createAdminClient().storage.from("wall-post-photos").download(result.data);
  if(file.error||!file.data)return reply("Photo unavailable.",404);
  // Storage may be slow: discard the bytes if scope/source access or attachment
  // identity changed during that request. Never cache a previous authorization.
  const latest=await client.rpc("get_wall_photo_path",{target_post:post,photo_position:Number(position)});
  if(latest.error||latest.data!==result.data)return reply("Photo unavailable.",404);
  return new Response(file.data,{headers:{...headers,"Content-Type":"image/jpeg"}});
 }catch{return reply("Photo unavailable.",503);}
}
