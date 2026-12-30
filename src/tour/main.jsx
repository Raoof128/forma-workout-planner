import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import Tour from "./Tour.jsx";
import "../studio-fonts.css";
import "./tour.css";

createRoot(document.getElementById("root")).render(
  <StrictMode>
    <Tour />
  </StrictMode>,
);
