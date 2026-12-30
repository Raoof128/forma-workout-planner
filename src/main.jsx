import "./browserValidation.js";
import React from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import ErrorBoundary from "./components/ErrorBoundary";
import { AccountProvider } from "./account/AccountProvider.jsx";
import "./styles.css";
import "./studio.css";

// Request a smaller layout viewport with the Android keyboard open. WebKit
// reports an error if this Chromium-specific token is present at parse time.
if ("virtualKeyboard" in navigator) {
  const viewport = document.querySelector('meta[name="viewport"]');
  if (viewport && !viewport.content.includes("interactive-widget="))
    viewport.content += ", interactive-widget=resizes-content";
}

createRoot(document.getElementById("root")).render(
  <React.StrictMode>
    <ErrorBoundary>
      <AccountProvider>
        <App />
      </AccountProvider>
    </ErrorBoundary>
  </React.StrictMode>,
);
