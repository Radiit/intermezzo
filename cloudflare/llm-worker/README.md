# intermezzo-llm

A free, OpenAI-compatible chat endpoint that the weekly fact pipeline calls.
It forwards to Workers AI and enforces a shared secret, a daily call cap and size limits.

Deploy (account id of the personal Cloudflare account, Workers Free plan):

```bash
export CLOUDFLARE_ACCOUNT_ID=<account id>
cd cloudflare/llm-worker
npx wrangler@4 kv namespace create CAP        # put the id into wrangler.toml
npx wrangler@4 secret put SHARED_SECRET       # same value as the GitHub secret FACTS_API_KEY
npx wrangler@4 deploy
```

GitHub settings: secret `FACTS_API_KEY` = the shared secret, variables `FACTS_PROVIDER=cloudflare`,
`FACTS_BASE_URL=https://intermezzo-llm.<subdomain>.workers.dev/v1`, optional `FACTS_MODEL`.
