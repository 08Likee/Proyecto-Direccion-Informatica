import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { loadEnvFile } from 'node:process';
// Mismo directorio raíz para backend/src y backend/dist, sin depender de cwd de npm.
export function loadLocalEnvironment(backendEntryDir:string): void {
 const file=resolve(backendEntryDir,'../../.env');
 if(existsSync(file))loadEnvFile(file);
}
