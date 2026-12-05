import assert from "node:assert/strict";
import { once } from "node:events";
import { test } from "node:test";

process.env.OPENROUTER_API_KEY = "test-only";
process.env.OPENROUTER_MODEL = "google/gemma-4-26b-a4b-it:free";
const { server } = await import("./server.js");

function samplePdf() {
  const stream = "BT /F1 12 Tf 50 650 Td (Synthetic report test only.) Tj ET\n";
  const objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    `<< /Length ${stream.length} >>\nstream\n${stream}endstream`
  ];
  let pdf = "%PDF-1.4\n";
  const offsets = objects.map((object, index) => {
    const offset = pdf.length;
    pdf += `${index + 1} 0 obj\n${object}\nendobj\n`;
    return offset;
  });
  // Keep the xref outside the legacy parser's first 1 KB scan window.
  pdf += `%${" ".repeat(1024)}\n`;
  const xref = pdf.length;
  pdf += `xref\n0 6\n0000000000 65535 f \n`;
  for (const offset of offsets) pdf += `${String(offset).padStart(10, "0")} 00000 n \n`;
  pdf += `trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  return new Blob([pdf], { type: "application/pdf" });
}

test("shared API uses OpenRouter for text, PDFs and follow-up, and surfaces throttling", async (t) => {
  const realFetch = globalThis.fetch;
  const prompts = [];
  let throttled = false;
  t.mock.method(globalThis, "fetch", async (url, options) => {
    if (!url.startsWith("https://openrouter.ai/")) return realFetch(url, options);
    assert.equal(options.headers.Authorization, "Bearer test-only");
    if (url.endsWith("/key")) return Response.json({ data: {} });
    if (throttled) return Response.json({}, { status: 429 });
    assert.ok(url.endsWith("/chat/completions"));
    const body = JSON.parse(options.body);
    assert.equal(body.model, process.env.OPENROUTER_MODEL);
    assert.equal(body.provider.data_collection, "deny");
    prompts.push(body.messages[0].content);
    return Response.json({ choices: [{ message: { content: '{"explanation":"Synthetic response","urgency":"self_care"}' } }] });
  });

  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  t.after(() => new Promise(resolve => server.close(resolve)));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = (path, body) => fetch(base + path, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body)
  });
  const health = await (await fetch(base + "/health")).json();
  assert.equal(health.ok, true);
  assert.equal(health.provider, "openrouter");

  const text = await (await post("/api/analyze", { text: "Synthetic entry" })).json();
  assert.equal(text.model, process.env.OPENROUTER_MODEL);
  assert.equal(JSON.parse(text.response).explanation, "Synthetic response");

  const form = new FormData();
  form.append("report", samplePdf(), "synthetic.pdf");
  const upload = await fetch(base + "/api/upload-report", { method: "POST", body: form });
  const report = await upload.json();
  assert.equal(upload.status, 200, JSON.stringify(report));
  assert.ok(report.sessionId);
  const chat = await post("/api/chat", { sessionId: report.sessionId, text: "Sample question" });
  assert.equal(chat.status, 200);
  assert.match(prompts[1], /Synthetic report test only/);
  assert.match(prompts[2], /Synthetic report test only[\s\S]+Sample question/);

  throttled = true;
  const limited = await post("/api/analyze", { text: "Synthetic entry" });
  assert.equal(limited.status, 429);
  assert.match((await limited.json()).error, /rate limited/);
});
