export function timelinePage(args:Record<string,unknown>){
 const id='00000000-0000-4000-8000-000000000123';
 const event={id,kind:'event',title:'Winter seminar',art:'Aikido',state:'past',location:'Chushin',description:'Practice and review',sort_key:'2026-02-02T12:30:00',event_time:'12:30:00'};
 const enrollment={id,kind:'enrollment',title:'Sample Member',description:'Joined Aikido at Chushin.',sort_key:'2026-01-10T00:00:00'};
 const first=args.filter_kind==='all'&&!args.before_id;
 const items=first||args.filter_kind==='past'?[event]:args.filter_kind==='updates'?[]:[enrollment];
 return {wall_name:args.target_dojo?'Chushin / Zhongxin':null,items,next_cursor:first?{id,kind:'event',sort_key:event.sort_key}:null};
}
