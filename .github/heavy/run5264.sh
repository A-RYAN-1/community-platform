set -eo pipefail
curl -fsSL https://bun.sh/install | bash -s "bun-v1.5.0" >/dev/null
ln -sf bun "$HOME/.bun/bin/bunx"
export PATH="$HOME/.bun/bin:$PATH"
bun install --frozen-lockfile >/dev/null
bun run build:shared >/dev/null & s=$!; bun run build:themes >/dev/null & t=$!; wait $s; wait $t
bun run build:components >/dev/null
status=0
case "$SHARD_INDEX" in
1) rm -f .github/heavy/*.mjs
   bun run lint:ci || { echo "FAILED lint:ci"; status=1; }
   bun run lint:design || { echo "FAILED lint:design"; status=1; }
   bunx react-router typegen >/dev/null; bunx tsc --noEmit || { echo "FAILED tsc"; status=1; }
   [ $status = 0 ] && echo "ok lint-and-types"; exit $status;;
2|3) timeout 900 bunx vitest run --shard="$((SHARD_INDEX - 1))/2" || { echo "FAILED unit"; exit 1; }; echo "ok unit $SHARD_INDEX"; exit 0;;
esac
export SUPABASE_INTERNAL_IMAGE_REGISTRY=ghcr.io
timeout 900 bunx supabase start -x studio,imgproxy,edge-runtime,logflare,vector,postgres-meta >/dev/null
eval "$(bunx supabase status -o env 2>/dev/null | grep -E '^(API_URL|ANON_KEY|SERVICE_ROLE_KEY|PUBLISHABLE_KEY|SECRET_KEY)=')"
export SUPABASE_API_URL="$API_URL" SUPABASE_KEY="${PUBLISHABLE_KEY:-$ANON_KEY}" SUPABASE_SERVICE_ROLE_KEY="${SECRET_KEY:-$SERVICE_ROLE_KEY}"
DB=postgresql://postgres:postgres@127.0.0.1:54322/postgres
dump() { psql "$DB" -At -v ON_ERROR_STOP=1 -f .github/heavy/check.sql; }
bun seed.ts; dump > "$OUT/first.txt"
bun seed.ts; dump > "$OUT/second.txt"
cat "$OUT/second.txt"
diff "$OUT/first.txt" "$OUT/second.txt" && echo "ok seed gives the same content twice" || { echo "FAILED seed differs between runs"; status=1; }
grep -q '^BAD' "$OUT/second.txt" && { echo "FAILED data checks"; status=1; } || echo "ok data checks"
export TENANT_ID=precious-plastic TOKEN_SECRET="$(openssl rand -hex 16)" STRIPE_WEBHOOK_SECRET="whsec_$(openssl rand -hex 16)"
export RESEND_API_KEY=re_test RESEND_BASE_URL=http://localhost:3459 VITE_SITE_VARIANT=test-ci
bun run build:vite >/dev/null
NODE_ENV=production PORT=3456 bun ./server.js > "$OUT/server.log" 2>&1 < /dev/null &
pid=$!
for i in $(seq 90); do curl -fs -o /dev/null http://localhost:3456/sign-in && break; sleep 2; done
W=$(mktemp -d); cp .github/heavy/pages.mjs "$W"; (cd "$W" && npm init -y >/dev/null && npm i playwright >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
mkdir -p "$OUT/pictures"
(cd "$W" && PICTURES="$OUT/pictures" timeout 400 node pages.mjs) || { echo "FAILED pages"; status=1; }
kill $pid || true
exit $status
