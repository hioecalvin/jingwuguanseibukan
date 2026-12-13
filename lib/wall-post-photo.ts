import {normalizeWallpaper} from "./wallpaper-image";

// Individual uploads stay below the hosting request-body limit, including headers.
export const WALL_POST_PHOTO_MAX_BYTES=4*1024*1024;
export async function readWallPostPhoto(request:Request):Promise<Buffer>{
 const reader=request.body?.getReader();if(!reader)throw new Error("Missing photo");
 const parts:Uint8Array[]=[];let length=0;
 try{while(true){const part=await reader.read();if(part.done)break;length+=part.value.byteLength;
  if(length>WALL_POST_PHOTO_MAX_BYTES){await reader.cancel();throw new Error("Photo too large");}parts.push(part.value);
 }}finally{reader.releaseLock();}
 return Buffer.concat(parts,length);
}
export async function normalizeWallPostPhoto(input:Buffer):Promise<Buffer>{
 if(input.length>WALL_POST_PHOTO_MAX_BYTES)throw new Error("Photo too large");
 const output=await normalizeWallpaper(input);
 if(output.length>WALL_POST_PHOTO_MAX_BYTES)throw new Error("Photo too large");return output;
}
