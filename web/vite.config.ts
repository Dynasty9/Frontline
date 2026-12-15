import path from "node:path"
import tailwindcss from "@tailwindcss/vite"
import react from "@vitejs/plugin-react"
import { defineConfig } from "vite"

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: { "@": path.resolve(import.meta.dirname, "./src") },
  },
  // The changelog page carries every release's notes as data (changelog.json,
  // about 1 MB) in its own lazily loaded chunk; the code chunks stay well under
  // Vite's usual 500 kB.
  build: { chunkSizeWarningLimit: 1500 },
})
