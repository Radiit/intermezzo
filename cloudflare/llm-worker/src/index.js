// Intermezzo LLM helper: a tiny OpenAI-compatible chat endpoint in front of
// Workers AI, used only by the weekly fact pipeline (scripts/generate_facts.py).
//
// Free by design:
//   * runs on the Workers AI free allowance (10,000 neurons/day). On the Workers
//     Free plan, going past it returns an error; nothing is billed.
//   * a daily call cap (DAILY_CALL_CAP) and per-request size limits stop a runaway
//     client long before the allowance matters.
//   * every request needs the shared secret (SHARED_SECRET), so strangers cannot
//     spend the allowance.

const DEFAULT_MODEL = "@cf/meta/llama-3.3-70b-instruct-fp8-fast";
const ALLOWED_MODELS = new Set([
  DEFAULT_MODEL,
  "@cf/google/gemma-4-26b-a4b-it",
  "@cf/meta/llama-4-scout-17b-16e-instruct",
  "@cf/mistralai/mistral-small-3.1-24b-instruct",
]);
const DAILY_CALL_CAP = 120;     // calls per UTC day, across all clients
const MAX_INPUT_CHARS = 30000;  // fact-check sends up to ~15k characters of page text
const MAX_OUTPUT_TOKENS = 800;

const json = (body, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

const error = (message, status, code) => json({ error: { message, code } }, status);

// Constant-time comparison, so response timing does not leak the secret.
function safeEqual(a, b) {
  const enc = new TextEncoder();
  const x = enc.encode(a), y = enc.encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

// Workers AI returns { response } for most models and an OpenAI-style
// { choices: [...] } for newer ones. Normalize both to plain text.
function textOf(out) {
  if (typeof out?.response === "string") return out.response;
  if (out?.response && typeof out.response === "object") return JSON.stringify(out.response);
  const content = out?.choices?.[0]?.message?.content;
  if (typeof content === "string") return content;
  return "";
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method !== "POST" || url.pathname !== "/v1/chat/completions") {
      return error("not found", 404, "not_found");
    }
    if (!env.SHARED_SECRET || !safeEqual(request.headers.get("authorization") ?? "", `Bearer ${env.SHARED_SECRET}`)) {
      return error("unauthorized", 401, "unauthorized");
    }

    const body = await request.json().catch(() => null);
    if (!body || !Array.isArray(body.messages) || body.messages.length === 0) {
      return error("messages is required", 400, "bad_request");
    }
    if (JSON.stringify(body.messages).length > MAX_INPUT_CHARS) {
      return error("input too large", 413, "too_large");
    }

    const model = ALLOWED_MODELS.has(body.model) ? body.model : DEFAULT_MODEL;
    const messages = [...body.messages];
    if (body.response_format?.type === "json_object") {
      messages.unshift({ role: "system", content: "Reply with one valid JSON object and nothing else: no prose, no code fences." });
    }

    // Daily cap (counted before the call, so failed calls count too).
    const day = new Date().toISOString().slice(0, 10);
    const key = `calls:${day}`;
    const used = parseInt((await env.CAP.get(key)) ?? "0", 10);
    if (used >= DAILY_CALL_CAP) {
      return error(`daily cap of ${DAILY_CALL_CAP} calls reached`, 429, "daily_cap");
    }
    await env.CAP.put(key, String(used + 1), { expirationTtl: 172800 });

    try {
      const out = await env.AI.run(model, {
        messages,
        max_tokens: Math.min(Number(body.max_tokens) || 600, MAX_OUTPUT_TOKENS),
        temperature: typeof body.temperature === "number" ? body.temperature : 0.2,
      });
      return json({
        id: `chatcmpl-${crypto.randomUUID()}`,
        object: "chat.completion",
        created: Math.floor(Date.now() / 1000),
        model,
        choices: [{ index: 0, message: { role: "assistant", content: textOf(out) }, finish_reason: "stop" }],
        usage: out?.usage ?? {},
      });
    } catch (e) {
      const message = String(e?.message ?? e);
      // Free allowance used up (Workers AI error 4006): report it as a rate limit.
      const exhausted = /4006|daily free allocation|used up/i.test(message);
      return error(message, exhausted ? 429 : 502, exhausted ? "free_allowance_used" : "upstream_error");
    }
  },
};
