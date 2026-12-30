// Routine image indices also round-trip through native clients. Never use
// imported workspace text as a URL or allow it to select a remote origin.
const covers = [
  {
    full: "/images/studio/upper.webp",
    small: "/images/studio/upper-432.webp",
    large: "/images/studio/upper-864.webp",
  },
  {
    full: "/images/studio/lower.webp",
    small: "/images/studio/lower-432.webp",
    large: "/images/studio/lower-864.webp",
  },
  {
    full: "/images/studio/full.webp",
    small: "/images/studio/full-432.webp",
    large: "/images/studio/full-864.webp",
  },
];

function cover(index) {
  return Number.isInteger(index) && index >= 0 && index < covers.length
    ? covers[index]
    : covers[0];
}

export function studioImage(index) {
  return cover(index).full;
}

export function cardImage(index) {
  const { small, large } = cover(index);
  return { src: large, srcSet: small + " 432w, " + large + " 864w" };
}

export function sessionBanner(index) {
  return index === 1 || index === 2
    ? studioImage(index)
    : "/images/studio/strength.webp";
}
