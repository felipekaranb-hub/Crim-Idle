import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { defineConfig } from 'vite'

export default defineConfig({
  // No GitHub Pages o app fica em /<repo>/; local e Hostinger usam a raiz.
  base: process.env.VITE_BASE ?? '/',
  plugins: [react(), tailwindcss()],
})
