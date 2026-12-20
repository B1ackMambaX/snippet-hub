import { createApi, fetchBaseQuery } from "@reduxjs/toolkit/query/react";
export const names = {
  javascript: "JavaScript",
  typescript: "TypeScript",
  python: "Python",
  java: "Java",
  csharp: "C#",
  go: "Go",
  sql: "SQL",
  bash: "Bash",
  html: "HTML",
  css: "CSS",
  json: "JSON",
  plaintext: "Текст",
};
export type Language = keyof typeof names;
export type Input = {
  title: string;
  description: string;
  language: Language;
  code: string;
};
export type Snippet = Input & {
  id: string;
  createdAt: string;
  updatedAt: string;
};
export const languages = Object.entries(names).map(([value, label]) => ({
  value,
  label,
}));
export const api = createApi({
  baseQuery: fetchBaseQuery({ baseUrl: "/api/snippets", timeout: 12000 }),
  tagTypes: ["Snippets"],
  endpoints: (b) => ({
    list: b.query<{ items: Snippet[] }, void>({
      query: () => "",
      providesTags: ["Snippets"],
    }),
    get: b.query<Snippet, string>({
      query: (id) => id,
      providesTags: ["Snippets"],
    }),
    create: b.mutation<Snippet, Input>({
      query: (body) => ({ url: "", method: "POST", body }),
      invalidatesTags: ["Snippets"],
    }),
    update: b.mutation<Snippet, { id: string; body: Partial<Input> }>({
      query: ({ id, body }) => ({ url: id, method: "PATCH", body }),
      invalidatesTags: ["Snippets"],
    }),
    remove: b.mutation<void, string>({
      query: (url) => ({ url, method: "DELETE" }),
      invalidatesTags: ["Snippets"],
    }),
  }),
});
