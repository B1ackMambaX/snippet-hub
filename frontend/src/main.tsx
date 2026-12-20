import { createRoot } from "react-dom/client";
import { Provider } from "react-redux";
import "primereact/resources/themes/lara-light-indigo/theme.css";
import "primeicons/primeicons.css";
import "highlight.js/styles/github-dark.css";
import "./style.css";
import { makeStore } from "./app/store";
import { App } from "./app/App";
createRoot(document.getElementById("root")!).render(
  <Provider store={makeStore()}>
    <App />
  </Provider>,
);
