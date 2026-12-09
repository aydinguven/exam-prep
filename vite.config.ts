import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { labBridgePlugin } from './scripts/lab-bridge.mjs';

export default defineConfig({
  plugins: [react(), labBridgePlugin(process.cwd())],
  server: {
    host: '127.0.0.1',
    port: 5173,
    // Progress lives in the browser per address, so the app must not drift to another port.
    strictPort: true,
    // build/lab/<course> is rewritten on every lab sync; a reload then would cut the sync off.
    watch: { ignored: ['**/build/**'] },
  },
});
