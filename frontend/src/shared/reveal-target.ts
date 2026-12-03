import {useEffect,useRef} from 'react';
// Focus follows the newly rendered result, not the click on an off-screen panel.
// No global scrolling, timer guesses or animation for reduced-motion users.
export function revealElement(node:HTMLElement|null){
 if(!node||!node.isConnected)return;
 node.focus({preventScroll:true});
 node.scrollIntoView({block:'start',behavior:window.matchMedia('(prefers-reduced-motion: reduce)').matches?'instant':'smooth'});
}
export function useRevealTarget<T extends HTMLElement>(key:string|boolean|null|undefined){
 const ref=useRef<T>(null);
 useEffect(()=>{
   if(!key)return;
   const frame=requestAnimationFrame(()=>revealElement(ref.current));
   return()=>cancelAnimationFrame(frame);
 },[key]);
 return ref;
}
