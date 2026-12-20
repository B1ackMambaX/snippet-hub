import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
const target = "http://127.0.0.1:4000";
export default defineConfig({
  plugins: [react()],
  server: { proxy: { "/api": target, "/health": target } },
  test: { environment: "jsdom" },
});
