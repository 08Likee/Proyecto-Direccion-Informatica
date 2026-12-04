export type Inline={kind:'text'|'strong'|'em'|'code';text:string};
export type Block={kind:'paragraph'|'heading'|'code'|'list'|'ordered'|'table';lines:string[];level?:number;language?:string;rows?:string[][];invalidRows?:number[]};
// All content remains literal React text. No HTML, link, image, or executable syntax.
export function inline(text:string):Inline[]{
 const result:Inline[]=[];const pattern=/(`[^`\n]+`|\*\*[^*\n]+\*\*|\*[^*\n]+\*)/g;let pos=0;
 for(const m of text.matchAll(pattern)){const i=m.index!;if(i>pos)result.push({kind:'text',text:text.slice(pos,i)});const raw=m[0];result.push(raw.startsWith('`')?{kind:'code',text:raw.slice(1,-1)}:raw.startsWith('**')?{kind:'strong',text:raw.slice(2,-2)}:{kind:'em',text:raw.slice(1,-1)});pos=i+raw.length;}
 if(pos<text.length)result.push({kind:'text',text:text.slice(pos)});return result;
}
// A separator is only a pipe outside a code span and not escaped. Never infer missing cells.
export function cells(line:string):string[]{
 const text=line.trim(),out:string[]=[];let part='',ticks=0;
 for(let i=0;i<text.length;i++){const ch=text[i];if(ch==='\\'&&text[i+1]==='|'){part+='|';i++;continue;}if(ch==='`'){let n=1;while(text[i+n]==='`')n++;part+='`'.repeat(n);if(!ticks)ticks=n;else if(ticks===n)ticks=0;i+=n-1;continue;}if(ch==='|'&&!ticks){out.push(part.trim());part='';}else part+=ch;}
 out.push(part.trim());if(text.startsWith('|'))out.shift();if(text.endsWith('|')&&out[out.length-1]==='')out.pop();return out;
}
const separator=(line:string)=>line.includes('|')&&cells(line).every(s=>/^:?-{3,}:?$/.test(s));
const marker=(line:string)=>/^\s*[-+*]\s+/.test(line)?'list':/^\s*\d+[.)]\s+/.test(line)?'ordered':null;
export function blocks(raw:string):Block[]{
 const lines=raw.replace(/\r\n?/g,'\n').split('\n');const result:Block[]=[];let i=0;
 while(i<lines.length){const line=lines[i];if(!line.trim()){i++;continue;}
  const fence=line.match(/^\s*```([A-Za-z0-9_-]{0,24})\s*$/);if(fence){const code:string[]=[];i++;while(i<lines.length&&!/^\s*```\s*$/.test(lines[i]))code.push(lines[i++]);if(i<lines.length)i++;result.push({kind:'code',lines:code,language:fence[1]});continue;}
  const head=line.match(/^(#{1,6})\s+(.+)$/);if(head){result.push({kind:'heading',level:head[1].length,lines:[head[2]]});i++;continue;}
  if(i+1<lines.length&&line.includes('|')&&separator(lines[i+1])){const h=cells(line);if(h.length>=2&&h.length<=12&&cells(lines[i+1]).length===h.length){const rows=[h],invalidRows:number[]=[];i+=2;while(i<lines.length&&lines[i].includes('|')&&lines[i].trim()&&rows.length<100&&!/^\s*```/.test(lines[i])){const rawRow=lines[i++],row=cells(rawRow);if(row.length===h.length)rows.push(row);else{invalidRows.push(rows.length);rows.push([rawRow]);}}result.push({kind:'table',lines:[],rows,...(invalidRows.length?{invalidRows}:{})});continue;}}
  const type=marker(line);if(type){const items:string[]=[];while(i<lines.length&&marker(lines[i])===type)items.push(lines[i++].replace(/^\s*(?:[-+*]|\d+[.)])\s+/,''));result.push({kind:type,lines:items});continue;}
  const paragraph=[line];i++;while(i<lines.length&&lines[i].trim()&&!/^\s*```/.test(lines[i])&&!/^#{1,6}\s+/.test(lines[i])&&!marker(lines[i])&&!(i+1<lines.length&&lines[i].includes('|')&&separator(lines[i+1])))paragraph.push(lines[i++]);result.push({kind:'paragraph',lines:paragraph});
 }
 return result;
}

// Explicit tiny diagram grammar: one relationship, three plain labels, no URLs or actions.
export function relation(language:string|undefined,lines:string[]):[string,string,string]|null{
 if(!['diagram','text',''].includes(language??'')||lines.length!==1)return null;
 const parts=lines[0].split('|').map(v=>v.trim());
 if(parts.length!==3||!parts.every(v=>v.length>=1&&v.length<=32&&/^[\p{L}\p{N} _.,()/-]+$/u.test(v)))return null;
 if(language!=='diagram'&&!/^(relación|relacion|relation|relationship|asociación|asociacion|association|trabaja en|works for|pertenece a|belongs to)$/iu.test(parts[1]))return null;
 return [parts[0],parts[1],parts[2]];
}
