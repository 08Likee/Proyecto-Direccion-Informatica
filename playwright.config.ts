import { defineConfig } from '@playwright/test';
export default defineConfig({testDir:'./tests/e2e',use:{baseURL:'http://127.0.0.1:5173',browserName:'chromium'},webServer:{command:'npm run dev:frontend',url:'http://127.0.0.1:5173',reuseExistingServer:false},projects:[{name:'desktop',use:{viewport:{width:1440,height:900}}},{name:'mobile',use:{viewport:{width:375,height:812}}}]});
