import {parseWallPost,type WallPost} from "./member-wall";
export type EnrolledClass={id:string;name:string;dojos:{id:string;name:string;status:string}[]};
export type ClassTimelineCursor={id:string;kind:"wall"|"announcement"|"event"|"enrollment";sort_key:string};
export type ClassTimelineItem=ClassTimelineCursor & ({kind:"wall";post:WallPost}|{kind:"announcement"|"event"|"enrollment";state?:string|null;art?:string|null;title:string;description:string;event_date?:string|null;event_time?:string|null;location?:string|null;created_at?:string});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function obj(v:unknown):Record<string,unknown>{if(!v||typeof v!=="object"||Array.isArray(v))throw Error("Invalid class response");return v as Record<string,unknown>;}
function text(v:unknown,max=1000):string{if(typeof v!=="string"||v.length>max)throw Error("Invalid class text");return v;}
function id(v:unknown){const s=text(v,36);if(!uuid.test(s))throw Error("Invalid class identifier");return s.toLowerCase();}
function sort(v:unknown){const s=text(v,40);if(!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?$/.test(s)||!Number.isFinite(Date.parse(s+"Z")))throw Error("Invalid timeline date");return s;}
export function parseEnrolledClasses(value:unknown):EnrolledClass[]{
 const rows=obj(value).classes;if(!Array.isArray(rows)||rows.length>100)throw Error("Invalid enrolled classes");
 const classes=rows.map(v=>{const r=obj(v);if(!Array.isArray(r.dojos)||r.dojos.length>100)throw Error("Invalid class dojos");return {id:id(r.id),name:text(r.name),dojos:r.dojos.map(v=>{const d=obj(v);return {id:id(d.id),name:text(d.name),status:text(d.status,60)};})};});
 if(new Set(classes.map(c=>c.id)).size!==classes.length||classes.some(c=>new Set(c.dojos.map(d=>d.id)).size!==c.dojos.length))throw Error("Duplicate enrolled classes");return classes;
}
export function parseClassTimeline(value:unknown):{items:ClassTimelineItem[];next_cursor:ClassTimelineCursor|null;wall_name?:string|null}{
 const p=obj(value);if(!Array.isArray(p.items)||p.items.length>50)throw Error("Invalid timeline");
 const items:ClassTimelineItem[]=p.items.map(v=>{const r=obj(v),identity=id(r.id),date=sort(r.sort_key);
  if(r.kind==="wall"){const post=parseWallPost(r.post);if(post.id.toLowerCase()!==identity)throw Error("Wrong wall post");return {kind:"wall",id:identity,sort_key:date,post};}
  if(r.kind!=="announcement"&&r.kind!=="event"&&r.kind!=="enrollment")throw Error("Invalid timeline kind");
  if(r.state!=null&&(!["past","upcoming","ongoing"].includes(String(r.state))||r.kind!=="event"))throw Error("Invalid event state");
  return {kind:r.kind,art:r.art==null?null:text(r.art),state:r.state==null?null:text(r.state,10),id:identity,sort_key:date,title:text(r.title,10000),description:r.description==null?"":text(r.description,100000),event_date:r.event_date==null?null:text(r.event_date,10),event_time:r.event_time==null?null:text(r.event_time,16),location:r.location==null?null:text(r.location,1000)};
 });
 if(new Set(items.map(x=>x.kind+":"+x.id)).size!==items.length)throw Error("Duplicate timeline items");
 let next_cursor:ClassTimelineCursor|null=null;
 if(p.next_cursor!==null){const c=obj(p.next_cursor);if(!["wall","announcement","event","enrollment"].includes(String(c.kind)))throw Error("Invalid cursor kind");next_cursor={id:id(c.id),kind:c.kind as ClassTimelineCursor["kind"],sort_key:sort(c.sort_key)};const last=items.at(-1);if(!last||last.id!==next_cursor.id||last.kind!==next_cursor.kind||last.sort_key!==next_cursor.sort_key)throw Error("Invalid timeline continuation");}
 return {items,next_cursor,...(p.wall_name==null?{}:{wall_name:text(p.wall_name,100)})};
}
