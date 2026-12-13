export type AppointmentScope = {classId:string;dojoId:string};
export type AppointmentScopeChoice = AppointmentScope & {id:string;className:string;dojoName:string};
export type AppointmentSource = {id:string;memberId:string;memberName:string;jsId:string;classId:string;className:string;recordedAt:string;originalDate:null;requiresDateConfirmation:true;currentlyAppointed:boolean};
export type AppointmentPage = {items:AppointmentSource[];nextCursor:string|null};
export type AppointmentPublication = {postId:string;revision:number;retracted:boolean;date:string;scopes:AppointmentScope[]};
export type AppointmentDraft = {requestId:string;sourceOccurrence:string;originalDate:string;sourceNote:string;scopes:AppointmentScope[];existing:{postId:string;revision:number}|null;retract:boolean};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function object(value:unknown):Record<string,unknown>{if(!value||typeof value!=="object"||Array.isArray(value))throw new Error("Invalid appointment response");return value as Record<string,unknown>;}
function text(value:unknown,max=1000):string{if(typeof value!=="string"||!value.trim()||value.length>max)throw new Error("Invalid appointment text");return value;}
function id(value:unknown):string{const result=text(value,36);if(!uuid.test(result))throw new Error("Invalid appointment identifier");return result;}
export function validAppointmentDate(value:string):boolean{
 if(!/^\d{4}-\d{2}-\d{2}$/.test(value)||value<"0001-01-01")return false;
 const date=new Date(`${value}T00:00:00.000Z`);
 return Number.isFinite(date.getTime())&&date.toISOString().slice(0,10)===value;
}
export function parseAppointmentPage(value:unknown,classId:string):AppointmentPage{
 const p=object(value);if(!Array.isArray(p.items)||p.items.length>25)throw new Error("Invalid appointment page");
 const seen=new Set<string>();
 const items=p.items.map(value=>{const row=object(value),sourceId=id(row.id),sourceClass=id(row.classId),recordedAt=text(row.recordedAt,50);
  if(seen.has(sourceId)||sourceClass!==classId||row.originalDate!==null||row.requiresDateConfirmation!==true||typeof row.currentlyAppointed!=="boolean"||!Number.isFinite(Date.parse(recordedAt)))throw new Error("Invalid appointment source");seen.add(sourceId);
  return {id:sourceId,memberId:id(row.memberId),memberName:text(row.memberName),jsId:text(row.jsId,40),classId:sourceClass,className:text(row.className),recordedAt,originalDate:null,requiresDateConfirmation:true,currentlyAppointed:row.currentlyAppointed} as AppointmentSource;
 });
 const nextCursor=p.nextCursor===null?null:id(p.nextCursor);
 if(nextCursor&&items.at(-1)?.id!==nextCursor)throw new Error("Invalid appointment cursor");
 return {items,nextCursor};
}
export function parseAppointmentPublication(value:unknown,classId:string,allowedScopes:readonly AppointmentScope[]):AppointmentPublication|null{
 if(value===null)return null;const p=object(value);
 if(!Number.isSafeInteger(p.revision)||(p.revision as number)<1||typeof p.retracted!=="boolean"||typeof p.date!=="string"||!validAppointmentDate(p.date)||!Array.isArray(p.scopes)||p.scopes.length<1||p.scopes.length>20)throw new Error("Invalid saved appointment");
 const seen=new Set<string>();
 const scopes=p.scopes.map(value=>{const s=object(value),c=id(s.classId),d=id(s.dojoId),key=`${c}:${d}`;
  if(c!==classId||seen.has(key)||!allowedScopes.some(a=>a.classId===c&&a.dojoId===d))throw new Error("Appointment scope unavailable");seen.add(key);return {classId:c,dojoId:d};});
 return {postId:id(p.postId),revision:p.revision as number,retracted:p.retracted,date:p.date,scopes};
}
export function createAppointmentDraft(input:{requestId:string;source:AppointmentSource;date:string;note:string;scopes:readonly AppointmentScope[];allowedScopes:readonly AppointmentScope[];schoolDate:string;confirmed:boolean;existing:AppointmentPublication|null;retract:boolean}):AppointmentDraft{
 if(!input.confirmed||!validAppointmentDate(input.date)||!validAppointmentDate(input.schoolDate)||input.date>input.schoolDate)throw new Error("Confirm the original appointment date.");
 const note=input.note.trim();if(!note||note.length>1000||/[\u0000-\u001f\u007f-\u009f]/.test(note))throw new Error("Add a short source note without line breaks.");
 if(!input.scopes.length||input.scopes.length>20||input.scopes.some(s=>s.classId!==input.source.classId||!input.allowedScopes.some(a=>a.classId===s.classId&&a.dojoId===s.dojoId)))throw new Error("Select the appointment’s class and dojos.");
 const scopes=[...new Map(input.scopes.map(s=>[`${s.classId}:${s.dojoId}`,{classId:id(s.classId),dojoId:id(s.dojoId)}])).values()].sort((a,b)=>a.dojoId.localeCompare(b.dojoId));
 if(input.retract&&!input.existing)throw new Error("Only a published appointment can be withdrawn.");
 const existing=input.existing?{postId:id(input.existing.postId),revision:input.existing.revision}:null;
 if(existing&&(!Number.isSafeInteger(existing.revision)||existing.revision<1))throw new Error("Reload the saved appointment.");
 return {requestId:id(input.requestId),sourceOccurrence:id(input.source.id),originalDate:input.date,sourceNote:note,scopes,existing,retract:input.retract};
}
