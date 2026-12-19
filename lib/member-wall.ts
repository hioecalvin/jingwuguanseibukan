import {parseWallAppearance,type WallAppearance} from "./wall-appearance";
export type WallPost = {
  id: string; title: string; description: string; event_date: string; event_time: string | null;
  event_timezone: string; historical: boolean; like_count: number; comment_count: number; liked: boolean;
  recorded_at?: string; revision?: number;
  can_comment: boolean; can_moderate: boolean;
  photos: number[];
  tagged_members: {member_id: string; name: string}[];
};
export type MemberWall = {
  member_id: string; name: string; can_edit: boolean; appearance: WallAppearance;
  wallpaper: {version: number; has_photo: boolean}; posts: WallPost[];
  next_cursor: {event_date: string; id: string} | null;
};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const date=/^\d{4}-\d{2}-\d{2}$/;
function object(value:unknown):Record<string,unknown>{if(!value || typeof value!=="object" || Array.isArray(value))throw new Error("Invalid wall response");return value as Record<string,unknown>;}
function text(value:unknown,max:number):string{if(typeof value!=="string" || value.length>max)throw new Error("Invalid wall response");return value;}
function count(value:unknown):number{if(typeof value!=="number" || !Number.isSafeInteger(value) || value<0)throw new Error("Invalid wall response");return value;}
function bool(value:unknown):boolean{if(typeof value!=="boolean")throw new Error("Invalid wall response");return value;}
export function parseWallPost(value:unknown):WallPost{
 const p=object(value);const id=text(p.id,36),event_date=text(p.event_date,10);
 if(!uuid.test(id)||!date.test(event_date)||!Array.isArray(p.tagged_members))throw new Error("Invalid wall response");
 const photos=p.photos??[];
 if(!Array.isArray(photos)||photos.length>6||photos.some(n=>!Number.isInteger(n)||n<1||n>6)||new Set(photos).size!==photos.length)throw new Error("Invalid wall photos");
 return {id,title:text(p.title,10000),description:text(p.description,100000),event_date,event_time:p.event_time===null?null:text(p.event_time,20),
  event_timezone:text(p.event_timezone,60),historical:bool(p.historical),like_count:count(p.like_count),comment_count:count(p.comment_count),liked:bool(p.liked),
  ...(p.recorded_at==null?{}:{recorded_at:text(p.recorded_at,60)}),
  ...(p.revision==null?{}:{revision:count(p.revision)}),
  can_comment:bool(p.can_comment),can_moderate:bool(p.can_moderate),
  photos:[...photos],
  tagged_members:p.tagged_members.map(value=>{const tag=object(value);return {member_id:text(tag.member_id,40),name:text(tag.name,1000)};})};
}
export type WallComment = {id:string;body:string;version:number;created_at:string;is_mine:boolean;author_name:string;author_member_id:string|null};
export type WallCommentPage = {comments:WallComment[];next_cursor:{created_at:string;id:string}|null};
export function parseWallComments(value:unknown):WallCommentPage{
 const p=object(value);if(!Array.isArray(p.comments)||p.comments.length>50)throw new Error("Invalid comments");
 const comments=p.comments.map(value=>{const c=object(value);const id=text(c.id,36),version=count(c.version);if(!uuid.test(id)||version<1)throw new Error("Invalid comment");
  return {id,version,body:text(c.body,2000),created_at:text(c.created_at,60),is_mine:bool(c.is_mine),author_name:text(c.author_name,1000),author_member_id:c.author_member_id===null?null:text(c.author_member_id,40)};
 });
 let next_cursor:WallCommentPage["next_cursor"]=null;
 if(p.next_cursor!==null){const c=object(p.next_cursor);const id=text(c.id,36);if(!uuid.test(id))throw new Error("Invalid cursor");next_cursor={id,created_at:text(c.created_at,60)};}
 return {comments,next_cursor};
}
export function parseMemberWall(value:unknown):MemberWall{
 const p=object(value),wallpaper=object(p.wallpaper);
 if(!Array.isArray(p.posts)||p.posts.length>50)throw new Error("Invalid wall response");
 let next_cursor:MemberWall["next_cursor"]=null;
 if(p.next_cursor!==null){const cursor=object(p.next_cursor);const id=text(cursor.id,36),event_date=text(cursor.event_date,10);if(!uuid.test(id)||!date.test(event_date))throw new Error("Invalid wall cursor");next_cursor={id,event_date};}
 return {member_id:text(p.member_id,40),name:text(p.name,1000),can_edit:bool(p.can_edit),appearance:parseWallAppearance(p.appearance),
  wallpaper:{version:count(wallpaper.version),has_photo:bool(wallpaper.has_photo)},posts:p.posts.map(parseWallPost),next_cursor};
}
export function appendWallPosts(existing:WallPost[],next:WallPost[]):WallPost[]{
 const seen=new Set(existing.map(post=>post.id));return [...existing,...next.filter(post=>{if(seen.has(post.id))return false;seen.add(post.id);return true;})];
}
