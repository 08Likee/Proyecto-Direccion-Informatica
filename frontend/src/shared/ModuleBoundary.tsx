import { Component, Suspense, type ReactNode } from 'react';
import type { Idioma } from './preferences';

type Props={idioma:Idioma;onExit:()=>void;entry?:boolean;children:ReactNode};
const copy={es:{loading:'Cargando módulo…',error:'No se pudo mostrar el módulo.',detail:'Volvé a un área disponible. Si el error persiste, cerrá sesión y recargá la aplicación. No se reenviarán operaciones automáticamente.',entry:'Volvé al portal. Si recibiste un enlace de activación o recuperación, abrí de nuevo el enlace original.',back:'Volver',reload:'Recargar aplicación'},en:{loading:'Loading module…',error:'The module could not be displayed.',detail:'Return to an available area. If the error persists, sign out and reload the application. Operations will not be resent automatically.',entry:'Return to the portal. If you received an activation or recovery link, reopen the original link.',back:'Go back',reload:'Reload application'}};
// A rejected lazy import is cached by React. Do not replay requests or pretend a remount retries the network.
export class ModuleBoundary extends Component<Props,{failed:boolean}>{
 state={failed:false};
 static getDerivedStateFromError(){return {failed:true};}
 render(){const t=copy[this.props.idioma];return this.state.failed?<section className="access-card" role="alert"><h2>{t.error}</h2><p>{this.props.entry?t.entry:t.detail}</p><button type="button" className="secondary" onClick={this.props.onExit}>{t.back}</button>{this.props.entry&&<button type="button" className="secondary" onClick={()=>window.location.reload()}>{t.reload}</button>}</section>:<Suspense fallback={<p className="access-card" role="status" aria-live="polite">{t.loading}</p>}>{this.props.children}</Suspense>;}
}
