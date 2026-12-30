// Browser-only projections of the exercise and artwork catalogues.
//
// Each sourced exercise's `description` is a 360-character preview of its full
// instructions, which the guide already loads lazily from instructions.json.
// In the browser the preview was only a loading placeholder, yet it made up
// about 60% of the compressed catalogue in the startup bundle. The JSON file,
// the API (which imports it through Node) and the iOS resources are unchanged.
const CATALOG = "/src/catalog/exercises.json";
const MEDIA = "/src/catalog/media.json";

export function leanCatalogRows(rows) {
  return rows.map((row) =>
    Object.fromEntries(
      Object.entries(row).filter(([key]) => key !== "description"),
    ),
  );
}

// The source catalogue keeps stable identifiers and SHA-256 receipts for
// the build checks. The browser needs those IDs only to join three tables
// within this single module. Dense indices keep the same property lookups
// without sending long keys repeatedly. Exercise IDs and image URLs stay
// stable, including their version queries. Never store a numeric index.
export function leanMediaCatalog(catalog) {
  const index = (table) =>
    new Map(Object.keys(table).map((key, position) => [key, position]));
  const assetIndex = index(catalog.assets);
  const previewIndex = index(catalog.previews);
  const assets = Object.values(catalog.assets).map((asset) => {
    const { src, width, height, title, kind, region, previewId } = asset;
    if (!previewIndex.has(previewId))
      throw new Error("Missing illustration preview for " + title);
    return {
      src,
      width,
      height,
      title,
      kind,
      region: region?.bounds ? { bounds: region.bounds } : region,
      previewId: previewIndex.get(previewId),
    };
  });
  const exercises = Object.entries(catalog.exercises).map(([id, entry]) => {
    if (!assetIndex.has(entry.assetId))
      throw new Error("Missing illustration for " + id);
    return [
      id,
      { assetId: assetIndex.get(entry.assetId), caption: entry.caption },
    ];
  });
  return {
    schemaVersion: catalog.schemaVersion,
    assets,
    previews: Object.values(catalog.previews).map(({ src }) => ({ src })),
    exercises: Object.fromEntries(exercises),
  };
}

export default function leanExerciseCatalog() {
  return {
    name: "forma-lean-exercise-catalog",
    enforce: "pre",
    transform(code, id) {
      const file = id.split("?")[0].replaceAll("\\", "/");
      if (file.endsWith(MEDIA))
        return {
          code: JSON.stringify(leanMediaCatalog(JSON.parse(code))),
          map: null,
        };
      if (file.endsWith(CATALOG))
        return {
          code: JSON.stringify(leanCatalogRows(JSON.parse(code))),
          map: null,
        };
      return null;
    },
  };
}
