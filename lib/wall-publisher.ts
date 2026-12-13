import type {WallScopeChoice, WallTagChoice} from "@/components/wall-composer";

export type WallPublishingContext = {canPublish:boolean; allowedScopes:WallScopeChoice[]; schoolDate:string; schoolTime:string; schoolTimezone:string};
export type WallTagPage = {candidates:WallTagChoice[]; next_cursor:{recordId:string}|null};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function object(value:unknown):Record<string,unknown>{if(!value||typeof value!=="object"||Array.isArray(value))throw new Error("Invalid publishing response");return value as Record<string,unknown>;}
function text(value:unknown,max:number):string{if(typeof value!=="string"||!value.length||value.length>max)throw new Error("Invalid publishing response");return value;}
function identifier(value:unknown){const result=text(value,36);if(!uuid.test(result))throw new Error("Invalid publishing identifier");return result;}
export function parseWallPublishingContext(value:unknown):WallPublishingContext{
 const p=object(value);
 if(typeof p.canPublish!=="boolean"||!Array.isArray(p.allowedScopes))throw new Error("Invalid publishing context");
 const schoolDate=text(p.schoolDate,10),schoolTime=text(p.schoolTime,5),schoolTimezone=text(p.schoolTimezone,60);
 if(!/^\d{4}-\d{2}-\d{2}$/.test(schoolDate)||!/^([01]\d|2[0-3]):[0-5]\d$/.test(schoolTime)||schoolTimezone!=="Asia/Jakarta")throw new Error("Invalid school clock");
 const seen=new Set<string>();
 const allowedScopes=p.allowedScopes.map(value=>{
  const s=object(value),classId=identifier(s.classId),dojoId=identifier(s.dojoId),id=text(s.id,73);
  if(id!==`${classId}:${dojoId}`||seen.has(id))throw new Error("Invalid scope");seen.add(id);
  return {id,classId,dojoId,className:text(s.className,1000),dojoName:text(s.dojoName,1000)};
 });
 if(!p.canPublish&&allowedScopes.length)throw new Error("Invalid denied context");
 return {canPublish:p.canPublish,allowedScopes,schoolDate,schoolTime,schoolTimezone};
}
export function parseWallTagPage(value:unknown,scopeIds:readonly string[]):WallTagPage{
 const p=object(value);
 if(!Array.isArray(p.candidates)||p.candidates.length>25)throw new Error("Invalid tag page");
 const seen=new Set<string>();
 const candidates=p.candidates.map(value=>{
  const c=object(value),recordId=identifier(c.recordId);
  if(seen.has(recordId)||!Array.isArray(c.scopeIds)||!c.scopeIds.length||c.scopeIds.some(scope=>typeof scope!=="string"||!scopeIds.includes(scope)))throw new Error("Invalid tag scope");
  seen.add(recordId);
  return {recordId,memberId:text(c.memberId,40),name:text(c.name,1000),scopeIds:c.scopeIds as string[]};
 });
 const next_cursor=p.next_cursor===null?null:{recordId:identifier(object(p.next_cursor).recordId)};
 if(next_cursor&&!candidates.some(candidate=>candidate.recordId===next_cursor.recordId))throw new Error("Invalid tag cursor");
 return {candidates,next_cursor};
}
