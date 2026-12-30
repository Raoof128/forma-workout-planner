// The label on the surrounding control carries the accessible name.
// Keep a fixed viewBox as the plate travels so selection never reflows a row.
function drawing(route) {
  switch (route) {
    case "overview":
      return (
        <>
          <path
            className="day-rays"
            d="M12 1.7v2.2M12 20.1v2.2M1.7 12h2.2M20.1 12h2.2M4.72 4.72l1.56 1.56M17.72 17.72l1.56 1.56M19.28 4.72l-1.56 1.56M6.28 17.72l-1.56 1.56"
          />
          <circle className="plate-face" cx="12" cy="12" r="4.75" />
          <circle
            className="plate-bore"
            cx="12"
            cy="12"
            r="1.55"
            stroke="none"
          />
        </>
      );
    case "routines":
      return (
        <>
          <path className="plate-face" d="m2 7 10-5 10 5-10 5z" />
          <path className="plate-edge" d="m2 12 10 5 10-5" />
          <path className="plate-edge" d="m2 17 10 5 10-5" />
        </>
      );
    case "library":
      return (
        <>
          <path className="page-leaf" d="M12 6Q8 3 2.3 4.2v14Q8 17 12 20Z" />
          <path className="page-leaf" d="M12 6Q16 3 21.7 4.2v14Q16 17 12 20Z" />
          <path
            strokeWidth="1.6"
            d="M5.3 8q1.8-.1 3.7.7M5.3 11.5q1.8-.1 3.7.7"
          />
        </>
      );
    case "history":
      return (
        <>
          <path d="M2.3 3.9v5.5h5.5M2.8 9a9.45 9.45 0 1 1 .4 7" />
          <path className="dial-hand" d="M12 6.9V12l3.65 2.35" />
        </>
      );
    case "progress":
      return (
        <g fill="currentColor" stroke="none">
          <rect
            className="volume-column"
            x="2.5"
            y="13.2"
            width="4.25"
            height="8"
            rx="1.3"
          />
          <rect
            className="volume-column"
            x="9.875"
            y="8"
            width="4.25"
            height="13.2"
            rx="1.3"
          />
          <rect
            className="volume-column"
            x="17.25"
            y="2.8"
            width="4.25"
            height="18.4"
            rx="1.3"
          />
        </g>
      );
    default:
      return null;
  }
}

export default function TrainingGlyph({ route, size = 22 }) {
  return (
    <svg
      className="training-glyph"
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
    >
      {drawing(route)}
    </svg>
  );
}
