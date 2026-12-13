export type WallPreferences={birthday_enabled:boolean;effective_birthday:boolean;can_enable_birthday:boolean;version:number};
export function parseWallPreferences(value:unknown):WallPreferences{
 if(!value||typeof value!=="object"||Array.isArray(value))throw new Error("Invalid preferences");
 const p=value as Record<string,unknown>;
 if(typeof p.birthday_enabled!=="boolean"||typeof p.effective_birthday!=="boolean"||typeof p.can_enable_birthday!=="boolean"||typeof p.version!=="number"||!Number.isSafeInteger(p.version)||p.version<0||p.effective_birthday&&(!p.birthday_enabled||!p.can_enable_birthday))throw new Error("Invalid preferences");
 return {birthday_enabled:p.birthday_enabled,effective_birthday:p.effective_birthday,can_enable_birthday:p.can_enable_birthday,version:p.version};
}
