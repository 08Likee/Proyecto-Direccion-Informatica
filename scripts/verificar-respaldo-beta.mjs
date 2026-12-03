import { resolve } from 'node:path';
import { verifyBackup } from './respaldo-aceptacion-beta.mjs';
if(process.argv.length!==3){console.error('Uso: npm run beta:verify-backup -- "ruta del respaldo"');process.exitCode=1;}
else{try{const folder=resolve(process.argv[2]);if(folder.endsWith('.partial'))throw Error('Respaldo incompleto');const result=await verifyBackup(folder);console.log(JSON.stringify(result,null,2));}catch{console.error('Integridad del respaldo no confirmada. No se modificaron archivos.');process.exitCode=1;}}
