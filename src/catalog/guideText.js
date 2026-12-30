// The catalogue mixes plain paragraphs with a small set of Markdown marks.
// Keep all content as strings. A guide cannot introduce links, images or HTML.
function splitSteps(line) {
  const heading = /^[ \t]*#{1,6} /.test(line);
  const numbered = /(?:^| )1\. /.test(line) && line.includes(" 2. ");
  let expected = 1;
  // Respect prose like "repeat step 1." and measurements such as "2.5".
  const steps = numbered
    ? line.replace(/(^| )(\d{1,2})\. /g, (match, prefix, number) => {
        if (Number(number) !== expected) return match;
        expected += 1;
        return (prefix ? "\n" : "") + number + ". ";
      })
    : line;
  const bullets = heading || /^(?:[ \t]*\* )|[:*] \* /m.test(steps);
  if (!bullets) return steps;
  return steps.replace(/^([ \t]*#{1,6}) \* /, "$1 ").replace(/ \* /g, "\n* ");
}

function inlineRuns(line) {
  const title = line.match(/^[ \t]*#{1,6} +(.+)/);
  if (title) return [{ style: "strong", text: title[1].replaceAll("**", "") }];
  const body = line.replace(/^[ \t]*[-+*] /, "• ");
  // Match balanced emphasis within one line. Unpaired punctuation stays visible.
  const runs = [];
  const spans = body.matchAll(/(\*\*|\*)([^\s*](?:[^*\n]*[^\s*])?)\1/g);
  let offset = 0;
  for (const span of spans) {
    const [match, marker, content] = span;
    const start = span.index;
    if (start > offset) runs.push({ text: body.slice(offset, start) });
    runs.push({ style: marker === "**" ? "strong" : "em", text: content });
    offset = start + match.length;
  }
  if (offset < body.length) runs.push({ text: body.slice(offset) });
  return runs;
}

export function guideRuns(text) {
  return text
    .split(/\r?\n/)
    .map(splitSteps)
    .join("\n")
    .split("\n")
    .flatMap((line, index) => [
      ...(index ? [{ text: "\n" }] : []),
      ...inlineRuns(line),
    ]);
}
