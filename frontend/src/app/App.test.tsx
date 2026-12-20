import { render, screen, cleanup, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Provider } from "react-redux";
import { afterEach, test, expect, vi } from "vitest";
import { App } from "./App";
import { makeStore } from "./store";
const code = "<script>alert(1)</script>",
  row = {
    id: "1",
    title: "Пример",
    description: "",
    code,
    language: "html",
    updatedAt: "2026-01-01",
  };
function start(fetcher: (req: Request) => Response | Promise<Response>) {
  const user = userEvent.setup();
  const Base = Request;
  vi.stubGlobal(
    "Request",
    class extends Base {
      constructor(url: string, init: RequestInit) {
        super(new URL(url, location.href), init);
      }
    },
  );
  vi.stubGlobal("fetch", fetcher);
  render(
    <Provider store={makeStore()}>
      <App />
    </Provider>,
  );
  return user;
}
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});
test("retry, empty, validation, rejected save and invalidation", async () => {
  let offline = true,
    reject = true,
    items: unknown[] = [];
  const user = start(async (req) => {
    if (offline) return new Response(null, { status: 503 });
    if (req.method === "GET") return Response.json({ items });
    if (reject)
      return Response.json(
        { error: { message: "Не сохранено" } },
        { status: 400 },
      );
    items = [{ ...row, ...(await req.json()) }];
    return Response.json(items[0], { status: 201 });
  });
  await screen.findByRole("alert");
  offline = false;
  await user.click(screen.getByText("Повторить"));
  await user.click(await screen.findByText("Создать первый сниппет"));
  const save = () => user.click(screen.getByText("Сохранить"));
  await save();
  await screen.findByText(/Укажите название/);
  await user.type(screen.getByLabelText("Название"), "Тест");
  await user.type(screen.getByLabelText("Код"), "42");
  await save();
  await screen.findByText("Не сохранено");
  reject = false;
  await save();
  await screen.findByText("Тест");
  expect(screen.queryByRole("dialog")).toBeNull();
});
test("filters together, escaped text and copy", async () => {
  const user = start(() =>
    Response.json({
      items: [
        row,
        { ...row, title: "Другой", id: "2" },
        { ...row, title: "Пример JS", id: "3", language: "javascript" },
      ],
    }),
  );
  await screen.findByText("Пример JS");
  await user.type(screen.getByLabelText("Поиск"), "пРи");
  await user.click(screen.getByText("Все языки", { selector: "span" }));
  await user.click(await screen.findByText("HTML", { selector: "li span" }));
  expect(screen.queryByText("Пример JS")).toBeNull();
  expect(screen.queryByText("Другой")).toBeNull();
  await user.click(screen.getByText("Пример"));
  const modal = await screen.findByRole("dialog");
  expect(modal.querySelector("script")).toBeNull();
  expect(modal.querySelector("code")?.textContent).toBe(code);
  vi.stubGlobal("isSecureContext", true);
  const copy = vi.spyOn(navigator.clipboard, "writeText").mockResolvedValue();
  await user.click(screen.getByText("Копировать"));
  await waitFor(() => expect(copy).toHaveBeenCalledWith(code));
  await screen.findByText("Скопировано");
  vi.stubGlobal("isSecureContext", false);
  await user.click(screen.getByText("Копировать"));
  await screen.findByText(/Выделите код/);
  expect(screen.queryByText("Скопировано")).toBeNull();
});
test("edit and confirm delete, refetch after each mutation", async () => {
  let items = [row];
  const user = start(async (req) => {
    if (req.method === "PATCH") {
      items = [{ ...row, ...(await req.json()) }];
      return Response.json(items[0]);
    }
    if (req.method === "DELETE") {
      items = [];
      return new Response(null, { status: 204 });
    }
    return Response.json({ items });
  });
  await user.click(await screen.findByText("Пример"));
  await user.click(screen.getByText("Редактировать"));
  await user.type(screen.getByLabelText("Название"), " 2");
  await user.click(screen.getByText("Сохранить"));
  await user.click(await screen.findByText("Пример 2"));
  await user.click(screen.getByText("Удалить"));
  await screen.findByText(/«Пример 2»/);
  expect(items).toHaveLength(1);
  await user.click(screen.getByText("Да, удалить"));
  await screen.findByText("Здесь пока нет сниппетов");
});
