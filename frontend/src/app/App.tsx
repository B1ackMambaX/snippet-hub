import { useState } from "react";
import { Button } from "primereact/button";
import { Dropdown } from "primereact/dropdown";
import { InputText } from "primereact/inputtext";
import { api, languages, names, type Snippet } from "../features/snippets/api";
import { Editor } from "../features/snippets/Editor";
import { Code } from "../features/snippets/Code";
export function App() {
  const { data, isLoading, isError, refetch } = api.useListQuery();
  const [query, search] = useState(""),
    [language, filter] = useState("all");
  const [dialog, open] = useState<Snippet | "new" | null>(null);
  const visible =
    data?.items.filter(
      (s) =>
        (language === "all" || s.language === language) &&
        s.title.toLowerCase().includes(query.trim().toLowerCase()),
    ) ?? [];
  const create = () => open("new");
  function close() {
    const trigger = document.getElementById(
      dialog && dialog !== "new" ? dialog.id : "new",
    );
    open(null);
    requestAnimationFrame(() => {
      (trigger?.isConnected
        ? trigger
        : document.getElementById("new")
      )?.focus();
    });
  }
  return (
    <>
      <header>
        <div>
          <h1>
            <i className="pi pi-code" />
            SnippetHub
          </h1>
          <Button
            id="new"
            label="Новый сниппет"
            icon="pi pi-plus"
            onClick={create}
          />
        </div>
      </header>
      <main>
        <h2>
          Мои сниппеты <small>{visible.length}</small>
        </h2>
        <section className="tools">
          <div>
            <i className="pi pi-search" />
            <InputText
              aria-label="Поиск"
              placeholder="Поиск по названию"
              type="search"
              value={query}
              onChange={(e) => search(e.target.value)}
            />
          </div>
          <Dropdown
            aria-label="Фильтр по языку"
            value={language}
            options={[{ label: "Все языки", value: "all" }, ...languages]}
            onChange={(e) => filter(e.value)}
          />
        </section>
        {isLoading ? (
          <p role="status">Загрузка…</p>
        ) : isError ? (
          <section className="empty">
            <p role="alert">Не удалось загрузить сниппеты</p>
            <Button label="Повторить" onClick={refetch} />
          </section>
        ) : !data?.items.length ? (
          <section className="empty">
            <i className="pi pi-folder-open" />
            <h3>Здесь пока нет сниппетов</h3>
            <Button outlined label="Создать первый сниппет" onClick={create} />
          </section>
        ) : !visible.length ? (
          <section className="empty">
            <h3>Ничего не найдено</h3>
            <Button
              label="Сбросить фильтры"
              onClick={() => {
                search("");
                filter("all");
              }}
            />
          </section>
        ) : (
          <section className="grid">
            {visible.map((s) => (
              <article key={s.id} onClick={() => open(s)}>
                <div className="meta">
                  <span className="tag">{names[s.language]}</span>
                  <time dateTime={s.updatedAt}>
                    {new Date(s.updatedAt).toLocaleDateString("ru-RU", {
                      day: "numeric",
                      month: "short",
                      year: "numeric",
                    })}
                  </time>
                </div>
                <h3>
                  <button id={s.id}>{s.title}</button>
                </h3>
                <p>{s.description}</p>
                <Code
                  language={s.language}
                  code={s.code.split("\n", 5).join("\n")}
                />
              </article>
            ))}
          </section>
        )}
      </main>
      {dialog && (
        <Editor item={dialog === "new" ? undefined : dialog} close={close} />
      )}
    </>
  );
}
