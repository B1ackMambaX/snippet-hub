import { configureStore } from "@reduxjs/toolkit";
import { api } from "../features/snippets/api";
export const makeStore = () =>
  configureStore({
    reducer: { [api.reducerPath]: api.reducer },
    middleware: (m) => m().concat(api.middleware),
  });
