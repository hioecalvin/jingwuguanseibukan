const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const makePost=(n:number)=>({id:id(n),recorded_at:new Date(Date.now()-300000).toISOString(),revision:1,title:`Shared event ${n}`,description:'A shared event. <script>must remain text</script>',event_date:'2020-06-07',event_time:null,event_timezone:'Asia/Jakarta',historical:true,like_count:0,comment_count:0,liked:false,can_comment:true,can_moderate:false,photos:[] as number[],tagged_members:[{member_id:'JS-0008',name:'Unclaimed Sample'}]});
type Comment={id:string;post_id:string;body:string;version:number;created_at:string;is_mine:boolean;author_name:string;author_member_id:string|null};
export const state={fail:false,hidden:false,other:false,loseCommentResponse:false,reads:0,comments:[] as Comment[],calls:[] as {name:string;args:Record<string,unknown>}[],appearance:{theme:'ink',background:'plain',version:0},posts:[makePost(401),makePost(402)]};
declare global{interface Window{__memberWallFixture:typeof state}}
window.__memberWallFixture=state;
const client={rpc:async(name:string,args:Record<string,unknown>)=>{
 state.calls.push({name,args});await new Promise(resolve=>setTimeout(resolve,25));
 if(state.fail)return {data:null,error:{message:'Synthetic failure'}};
 if(name==='get_wall_post')return {error:null,data:state.hidden?null:state.posts.find(post=>post.id===args.target_post)};
 if(name==='get_wall_comments')return {error:null,data:state.hidden?null:{comments:state.comments.filter(c=>c.post_id===args.target_post),next_cursor:null}};
 if(name==='save_wall_comment'){
  const post=state.posts.find(post=>post.id===args.target_post);
  if(state.hidden||!post?.can_comment)return {data:null,error:{message:'Denied'}};
  let comment=state.comments.find(c=>c.id===args.comment_id);
  if(comment){
   if(!comment.is_mine||comment.post_id!==args.target_post)return {data:null,error:{message:'Denied'}};
   if(args.expected_version===0){if(comment.version!==1||comment.body!==args.comment_body)return {data:null,error:{message:'Stale'}};}
   else {if(comment.version!==args.expected_version)return {data:null,error:{message:'Stale'}};comment.body=String(args.comment_body);comment.version++;}
  }else{
   comment={id:String(args.comment_id),post_id:String(args.target_post),body:String(args.comment_body),version:1,created_at:'2026-11-14T01:00:00Z',is_mine:true,author_name:'Ari Sample',author_member_id:'JS-DEMO-01'};
   state.comments.push(comment);post.comment_count++;
  }
  if(state.loseCommentResponse){state.loseCommentResponse=false;return {data:null,error:{message:'Lost response after commit'}};}
  return {data:{...comment},error:null};
 }
 if(name==='delete_wall_comment'){
  const post=state.posts.find(post=>post.id===args.target_post),comment=state.comments.find(c=>c.id===args.comment_id&&c.post_id===args.target_post);
  if(state.hidden||!post||!comment||(!comment.is_mine&&!post.can_moderate)||comment.version!==args.expected_version)return {data:null,error:{message:'Denied or stale'}};
  state.comments=state.comments.filter(c=>c.id!==comment.id);post.comment_count--;return {data:true,error:null};
 }
 if(name==='get_member_wall_by_js_id'){
  state.reads++;if(state.hidden)return {data:null,error:null};
  const second=!!args.before_id;
  return {error:null,data:{member_id:String(args.target_js_id),name:'Ari Sample',can_edit:!state.other,appearance:state.appearance,wallpaper:{version:0,has_photo:false},
   posts:second?state.posts:[state.posts[0]],next_cursor:second?null:{event_date:'2020-06-07',id:id(401)}}};
 }
 if(name==='get_member_profile_by_js_id')return {error:null,data:{
  member_id:args.target_js_id,is_self:!state.other&&!location.search.includes('wrong-owner'),
  enrollments:[
   {class_name:'Aikido',joined_date:'2010-05-02',membership_id:id(90),rank_name:'3rd Kyu',home_dojo:'Current location'},
   {class_name:'Karate',joined_date:'2021-10-04',membership_id:null,rank_name:null},
   {class_name:'Undated',joined_date:null},{class_name:'Future',joined_date:'2999-01-01'},
   {class_name:'Unknown',joined_date:'0000-01-01'},{class_name:'Invalid',joined_date:'2023-02-29'}
  ]}};
 if(name==='get_membership_current_rank_date'&&args.target_membership_id===id(90))return {data:'2024-05-15',error:null};
 if(name==='save_my_wall_appearance'){
  if(state.other||args.expected_version!==state.appearance.version)return {data:null,error:{message:'Denied'}};
  state.appearance={theme:String(args.chosen_theme),background:String(args.chosen_background),version:state.appearance.version+1};return {data:state.appearance,error:null};
 }
 if(name==='set_wall_like'){
  const post=state.posts.find(post=>post.id===args.target_post);if(!post)return {data:null,error:{message:'Missing'}};
  post.liked=Boolean(args.liked);post.like_count=post.liked?1:0;return {data:{...post},error:null};
 }
 throw new Error(`Unexpected fixture RPC ${name}`);
}};
export function createClient(){return client;}
