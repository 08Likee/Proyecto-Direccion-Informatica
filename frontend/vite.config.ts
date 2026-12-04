import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Solo el servidor efímero de Playwright: nunca reenviar una API no interceptada.
const simulatedApi=process.env.DI_E2E_API_SIMULADA==='1';
export default defineConfig({
 plugins:[react(),...(simulatedApi?[{
  name:'e2e-api-guard',
  configureServer(server:import('vite').ViteDevServer){
   server.middlewares.use((req,res,next)=>{
    if(!/^\/api(?:\/|\?|$)/.test(req.url??''))return next();
    res.statusCode=503;res.setHeader('Content-Type','application/json');res.end(JSON.stringify({message:'API de prueba no interceptada; proxy desactivado'}));
   });
  }
 }]:[])],
 build:{manifest:true},
 server:{host:'127.0.0.1',port:5173,strictPort:true,proxy:simulatedApi?undefined:{'/api':'http://127.0.0.1:3000'}}
});
