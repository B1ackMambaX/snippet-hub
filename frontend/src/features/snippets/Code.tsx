import { useMemo } from "react";
import hljs from "highlight.js/lib/core";
import javascript from "highlight.js/lib/languages/javascript";
import typescript from "highlight.js/lib/languages/typescript";
import python from "highlight.js/lib/languages/python";
import java from "highlight.js/lib/languages/java";
import csharp from "highlight.js/lib/languages/csharp";
import go from "highlight.js/lib/languages/go";
import sql from "highlight.js/lib/languages/sql";
import bash from "highlight.js/lib/languages/bash";
import html from "highlight.js/lib/languages/xml";
import css from "highlight.js/lib/languages/css";
import json from "highlight.js/lib/languages/json";
import plaintext from "highlight.js/lib/languages/plaintext";
import type { Input } from "./api";
for (const [name, grammar] of Object.entries({
  javascript,
  typescript,
  python,
  java,
  csharp,
  go,
  sql,
  bash,
  html,
  css,
  json,
  plaintext,
}))
  hljs.registerLanguage(name, grammar);
export function Code({ code, language }: Pick<Input, "language" | "code">) {
  // Вставляем только результат highlight.js: библиотека экранирует исходный текст.
  const markup = useMemo(
    () => hljs.highlight(code, { language }).value,
    [code, language],
  );
  return (
    <pre tabIndex={0}>
      <code dangerouslySetInnerHTML={{ __html: markup }} />
    </pre>
  );
}
