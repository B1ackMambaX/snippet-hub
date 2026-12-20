import { useState } from "react";
import { Dialog } from "primereact/dialog";
import { InputText } from "primereact/inputtext";
import { InputTextarea } from "primereact/inputtextarea";
import { Dropdown } from "primereact/dropdown";
import { Button } from "primereact/button";
import { api, languages, names, type Input, type Snippet } from "./api";
import { Code } from "./Code";
export function Editor({ item, close }: { item?: Snippet; close: () => void }) {
  const [mode, setMode] = useState<"view" | "form" | "delete">(
    item ? "view" : "form",
  );
  const [title, setTitle] = useState(item?.title ?? ""),
    [description, setDescription] = useState(item?.description ?? ""),
    [code, setCode] = useState(item?.code ?? ""),
    [language, setLanguage] = useState<Input["language"]>(
      item?.language ?? "javascript",
    );
  const [error, setError] = useState(""),
    [feedback, setFeedback] = useState("");
  const [create, c] = api.useCreateMutation(),
    [update, u] = api.useUpdateMutation(),
    [remove, r] = api.useRemoveMutation();
  const busy = c.isLoading || u.isLoading || r.isLoading;
  async function submit() {
    if (busy) return;
    setError("");
    const body = { title: title.trim(), language, description, code };
    try {
      if (mode === "delete" && item) await remove(item.id).unwrap();
      else if (!body.title || body.title.length > 120)
        return setError("Укажите название до 120 символов");
      else if (!code.trim() || code.length > 50000)
        return setError("Введите код до 50 000 символов");
      else if (description.length > 500)
        return setError("Описание длиннее 500 символов");
      else if (item) await update({ id: item.id, body }).unwrap();
      else await create(body).unwrap();
      close();
    } catch (e) {
      setError(
        (e as { data?: { error?: { message?: string } } }).data?.error
          ?.message || "Ошибка запроса. Повторите попытку.",
      );
    }
  }
  async function copy() {
    try {
      if (!window.isSecureContext || !navigator.clipboard) throw Error();
      await navigator.clipboard.writeText(code);
      setFeedback("Скопировано");
    } catch {
      setFeedback("Выделите код и нажмите Ctrl+C или ⌘C");
    }
  }
  function cancel() {
    if (busy) return;
    if (mode === "delete") {
      setError("");
      setMode("view");
    } else close();
  }
  return (
    <Dialog
      visible
      onHide={cancel}
      closable={!busy}
      closeOnEscape={!busy}
      modal
      header={
        mode === "delete"
          ? "Удалить сниппет?"
          : mode === "form"
            ? item
              ? "Редактирование"
              : "Новый сниппет"
            : title
      }
      style={{ width: "46rem", maxWidth: "95vw" }}
    >
      {mode === "view" ? (
        <>
          <span className="tag">{names[language]}</span>
          <p className="description">{description}</p>
          <Code code={code} language={language} />
          <p role="status">{feedback}</p>
          <div className="actions">
            <Button label="Копировать" icon="pi pi-copy" onClick={copy} />
            <Button
              outlined
              label="Редактировать"
              onClick={() => setMode("form")}
            />
            <Button
              text
              severity="danger"
              label="Удалить"
              onClick={() => setMode("delete")}
            />
          </div>
        </>
      ) : (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            void submit();
          }}
        >
          {mode === "delete" ? (
            <p>«{title}» будет удалён без возможности восстановления.</p>
          ) : (
            <>
              <label htmlFor="title">Название</label>
              <InputText
                id="title"
                autoFocus
                value={title}
                onChange={(e) => setTitle(e.target.value)}
              />
              <label htmlFor="language">Язык</label>
              <Dropdown
                inputId="language"
                options={languages}
                value={language}
                onChange={(e) => setLanguage(e.value)}
              />
              <label htmlFor="description">Описание (необязательно)</label>
              <InputTextarea
                rows={2}
                id="description"
                maxLength={500}
                value={description}
                onChange={(e) => setDescription(e.target.value)}
              />
              <label htmlFor="code">Код</label>
              <InputTextarea
                rows={10}
                id="code"
                spellCheck={false}
                maxLength={50000}
                value={code}
                onChange={(e) => setCode(e.target.value)}
              />
            </>
          )}
          {error && <p role="alert">{error}</p>}
          <div className="actions">
            <Button
              type="button"
              text
              disabled={busy}
              label="Отмена"
              onClick={cancel}
            />
            <Button
              loading={busy}
              disabled={busy}
              severity={mode === "delete" ? "danger" : undefined}
              label={mode === "delete" ? "Да, удалить" : "Сохранить"}
            />
          </div>
        </form>
      )}
    </Dialog>
  );
}
