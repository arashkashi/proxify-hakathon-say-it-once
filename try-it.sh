#!/bin/sh
# Builds a small shop backend for trying Proxify: a payments folder that a teammate
# is refactoring on a branch, an API folder, and tests that need a test database first.
# Usage: ./try-it.sh [target-dir]   (default: ~/shopfront)
set -e
DIR="${1:-$HOME/shopfront}"
if [ -e "$DIR" ]; then echo "$DIR already exists; remove it first" >&2; exit 1; fi
mkdir -p "$DIR" && cd "$DIR"
git init -q -b main
git config user.name "${DEMO_USER:-$(git config --global user.name || echo You)}"

mkdir -p src/payments src/api test scripts

cat > package.json <<'EOF'
{
  "name": "shopfront",
  "private": true,
  "scripts": {
    "test": "node --test test/*.test.js"
  }
}
EOF

cat > Makefile <<'EOF'
# Starts the local test database (simulated) on port 5433.
test-db:
	@mkdir -p .testdb && echo 5433 > .testdb/port && echo "test database ready on 127.0.0.1:5433"
.PHONY: test-db
EOF

cat > scripts/db.js <<'EOF'
const fs = require('fs');
const path = require('path');
function connect() {
  const port = path.join(__dirname, '..', '.testdb', 'port');
  if (!fs.existsSync(port)) {
    const e = new Error('connect ECONNREFUSED 127.0.0.1:5433');
    e.code = 'ECONNREFUSED';
    throw e;
  }
  return { query: () => [] };
}
module.exports = { connect };
EOF

cat > src/payments/refund.js <<'EOF'
// Refunds are calculated in euros.
function refundAmount(total, percent) {
  return total * percent / 100;
}
module.exports = { refundAmount };
EOF

cat > src/api/orders.js <<'EOF'
const orders = [];
function createOrder(items) {
  const order = { id: orders.length + 1, items, createdAt: new Date().toISOString() };
  orders.push(order);
  return order;
}
module.exports = { createOrder };
EOF

cat > test/refund.test.js <<'EOF'
const test = require('node:test');
const assert = require('node:assert');
const db = require('../scripts/db');
const { refundAmount } = require('../src/payments/refund');

test('refund uses the database', () => {
  db.connect();
  assert.ok(refundAmount(100, 10) > 0);
});
EOF

cat > test/orders.test.js <<'EOF'
const test = require('node:test');
const assert = require('node:assert');
const db = require('../scripts/db');
const { createOrder } = require('../src/api/orders');

test('orders are stored', () => {
  db.connect();
  assert.equal(createOrder(['book']).id, 1);
});
EOF

printf '.testdb/\nnode_modules/\n' > .gitignore
cat > README.md <<'EOF'
# shopfront

Small shop backend: payments (refunds) and an orders API.
EOF
git add -A && git commit -qm "Shopfront: payments, orders API and tests"

# A teammate's refactor on its own branch.
git checkout -qb lena/payments-v2
cat > src/payments/refund.js <<'EOF'
// Payments v2: all amounts are integer cents.
function refundAmount(totalCents, percent) {
  return (totalCents * percent) / 100;
}
module.exports = { refundAmount };
EOF
git -c user.name="Lena" -c user.email="lena@example.com" commit -qam "Payments v2: amounts in integer cents"
git checkout -q main

echo "Demo project ready at $DIR"
