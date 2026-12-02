// La validación del servidor sigue siendo autoritativa. No normalizar la contraseña.
export function passwordRules(value: string) {
  return [
    {key:'length',ok:[...value].length>=10 && new TextEncoder().encode(value).length<=1024},
    {key:'upper',ok:/\p{Lu}/u.test(value)},
    {key:'lower',ok:/\p{Ll}/u.test(value)},
    {key:'digit',ok:/\p{Nd}/u.test(value)},
    {key:'symbol',ok:/[\p{P}\p{S}]/u.test(value)},
    {key:'control',ok:!/[\p{Cc}\p{Cf}]/u.test(value)},
  ];
}
export const validNewPassword=(value:string)=>passwordRules(value).every(r=>r.ok);
