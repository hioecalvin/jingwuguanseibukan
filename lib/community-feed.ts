import {parseWallPost, type WallPost} from "./member-wall";

export type FeedItem = {kind:"wall";id:string;post:WallPost} | {kind:"announcement";id:string;title:string;description:string;created_at:string};
export type FeedCursor = {id:string;sort_key:string} | {id:string;event_date:string};
export type FeedPage = {items:FeedItem[];next_cursor:FeedCursor|null;wall_name?:string|null};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const day=/^\d{4}-\d{2}-\d{2}$/;
const timestamp=/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?$/;
function object(value:unknown):Record<string,unknown>{if(!value||typeof value!=="object"||Array.isArray(value))throw new Error("Invalid feed");return value as Record<string,unknown>;}
function text(value:unknown,max:number):string{if(typeof value!=="string"||value.length>max)throw new Error("Invalid feed");return value;}
function id(value:unknown):string{const result=text(value,36);if(!uuid.test(result))throw new Error("Invalid feed ID");return result.toLowerCase();}
function validDay(value:unknown):string{const result=text(value,10);if(!day.test(result)||!Number.isFinite(Date.parse(result))||new Date(result).toISOString().slice(0,10)!==result)throw new Error("Invalid feed date");return result;}
function validSort(value:unknown):string{const result=text(value,32);if(!timestamp.test(result)||!Number.isFinite(Date.parse(result+'Z')))throw new Error("Invalid feed cursor");return result;}

export function parseCommunityFeed(value:unknown,dojo=false):FeedPage{
 const page=object(value),rows=dojo?page.posts:page.items;
 if(!Array.isArray(rows)||rows.length>50)throw new Error("Invalid feed page");
 const items:FeedItem[]=rows.map(value=>{
  if(dojo){const parsed=parseWallPost(value),post={...parsed,id:id(parsed.id)};return {kind:"wall",id:post.id,post};}
  const item=object(value),itemId=id(item.id);validSort(item.sort_key);
  if(item.kind==="wall"){
   const parsed=parseWallPost(item.post),post={...parsed,id:id(parsed.id)};
   if(post.id!==itemId||post.historical)throw new Error("Invalid Home post");
   return {kind:"wall",id:itemId,post};
  }
  if(item.kind!=="announcement")throw new Error("Invalid feed kind");
  const created_at=text(item.created_at,40);
  if(!/^\d{4}-\d{2}-\d{2}T.*(?:Z|[+-]\d{2}:\d{2})$/.test(created_at)||!Number.isFinite(Date.parse(created_at)))throw new Error("Invalid announcement date");
  return {kind:"announcement",id:itemId,title:text(item.title,10000),description:text(item.description,100000),created_at};
 });
 if(new Set(items.map(item=>item.id)).size!==items.length)throw new Error("Duplicate feed IDs");
 let next_cursor:FeedCursor|null=null;
 if(page.next_cursor!==null){
  const cursor=object(page.next_cursor),cursorId=id(cursor.id);
  if(!items.length||items.at(-1)?.id!==cursorId)throw new Error("Invalid feed continuation");
  if(dojo){const event_date=validDay(cursor.event_date),last=items.at(-1);if(last?.kind!=="wall"||event_date!==last.post.event_date)throw new Error("Invalid dojo cursor");next_cursor={id:cursorId,event_date};}
  else {const sort_key=validSort(cursor.sort_key);if(sort_key!==object(rows.at(-1)).sort_key)throw new Error("Invalid Home cursor");next_cursor={id:cursorId,sort_key};}
 }
 const wallName=dojo&&page.wall_name!==undefined?{wall_name:page.wall_name===null?null:text(page.wall_name,100)}:{};
 return {items,next_cursor,...wallName};
}

export function appendFeedItems(current:FeedItem[],next:FeedItem[]):FeedItem[]{
 const seen=new Set(current.map(item=>item.id));
 return [...current,...next.filter(item=>{if(seen.has(item.id))return false;seen.add(item.id);return true;})];
}
