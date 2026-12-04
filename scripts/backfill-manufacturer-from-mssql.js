/**
 * Backfill public.products.manufacturer из dbo.Items.Manager (только пустые поля).
 *
 * Env (.env): SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, MSSQL_* (как sync.js)
 *
 *   node scripts/backfill-manufacturer-from-mssql.js --dry-run
 *   node scripts/backfill-manufacturer-from-mssql.js --apply
 */

require('dotenv').config();

const sql = require('mssql');
const { createClient } = require('@supabase/supabase-js');

const ARGS = new Set(process.argv.slice(2));
const DRY_RUN = ARGS.has('--dry-run');
const APPLY = ARGS.has('--apply');

if (!DRY_RUN && !APPLY) {
  console.error('Укажите --dry-run или --apply');
  process.exit(1);
}
if (DRY_RUN && APPLY) {
  console.error('Нельзя одновременно --dry-run и --apply');
  process.exit(1);
}

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

const MSSQL_CONFIG = {
  server: process.env.MSSQL_HOST || '211.176.43.226',
  port: Number(process.env.MSSQL_PORT || 1433),
  user: process.env.MSSQL_USER || 'DrJ_Reader',
  password: process.env.MSSQL_PASSWORD || 'Read_only11!',
  database: process.env.MSSQL_DATABASE || 'DrJaw',
  connectionTimeout: Number(process.env.MSSQL_CONNECT_TIMEOUT_MS || 30000),
  requestTimeout: Number(process.env.MSSQL_QUERY_TIMEOUT_MS || 120000),
  options: { encrypt: false, trustServerCertificate: true },
};

const PAGE_SIZE = 1000;

function requireEnv() {
  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error(
      'Задайте SUPABASE_URL и SUPABASE_SERVICE_ROLE_KEY в .env (service_role).',
    );
  }
}

function isEmptyManufacturer(v) {
  const t = v == null ? '' : String(v).trim();
  return t === '';
}

function brandKey(v) {
  if (isEmptyManufacturer(v)) return '(empty)';
  return String(v).trim();
}

function tallyDistribution(products, manufacturerField = 'manufacturer') {
  const map = new Map();
  for (const p of products) {
    const k = brandKey(p[manufacturerField]);
    map.set(k, (map.get(k) ?? 0) + 1);
  }
  return [...map.entries()]
    .map(([brand, count]) => ({ brand, count }))
    .sort((a, b) => b.count - a.count);
}

async function fetchAllProducts(supabase) {
  const all = [];
  let from = 0;
  for (;;) {
    const to = from + PAGE_SIZE - 1;
    const { data, error } = await supabase
      .from('products')
      .select('id, sku, manufacturer')
      .order('id', { ascending: true })
      .range(from, to);
    if (error) throw error;
    if (!data?.length) break;
    all.push(...data);
    if (data.length < PAGE_SIZE) break;
    from += PAGE_SIZE;
  }
  return all;
}

async function loadMssqlMaps(pool) {
  const result = await pool.request().query(`
    SELECT
      CAST(i.Id AS varchar(32)) AS item_id,
      LTRIM(RTRIM(i.Articul)) AS articul,
      LTRIM(RTRIM(i.Manager)) AS manager
    FROM dbo.Items AS i
    WHERE i.Manager IS NOT NULL AND LTRIM(RTRIM(i.Manager)) <> ''
  `);

  const byId = new Map();
  const bySku = new Map();

  for (const r of result.recordset) {
    const id = String(r.item_id).trim();
    const sku = String(r.articul ?? '').trim();
    const mgr = String(r.manager ?? '').trim();
    if (id) byId.set(id, mgr);
    if (sku) {
      if (!bySku.has(sku)) bySku.set(sku, new Set());
      bySku.get(sku).add(mgr);
    }
  }

  const skuUnique = new Map();
  const bySkuMulti = new Map();
  for (const [sku, set] of bySku) {
    if (set.size === 1) skuUnique.set(sku, [...set][0]);
    else bySkuMulti.set(sku, [...set]);
  }

  return {
    byId,
    skuUnique,
    bySkuMulti,
    skuAmbiguousCount: bySkuMulti.size,
  };
}

/**
 * @returns {{ manager: string, via: 'id'|'sku' } | null}
 */
function resolveManager(product, byId, skuUnique) {
  const pid = String(product.id ?? '').trim();
  const sku = String(product.sku ?? '').trim();

  const mgrById = pid ? byId.get(pid) : undefined;
  if (mgrById) return { manager: mgrById, via: 'id' };

  if (sku && skuUnique.has(sku)) {
    return { manager: skuUnique.get(sku), via: 'sku' };
  }

  return null;
}

function planUpdates(products, byId, skuUnique, bySkuMulti) {
  const stats = {
    productsTotal: products.length,
    manufacturerEmpty: 0,
    manufacturerFilled: 0,
    matchById: 0,
    matchBySkuOnly: 0,
    noMssqlMatch: 0,
    skuAmbiguousSkipped: 0,
    conflicts: 0,
    conflictSamples: [],
    updates: [],
    brandsInUpdates: new Map(),
  };

  for (const p of products) {
    if (!isEmptyManufacturer(p.manufacturer)) {
      stats.manufacturerFilled += 1;
      continue;
    }
    stats.manufacturerEmpty += 1;

    const pid = String(p.id ?? '').trim();
    const sku = String(p.sku ?? '').trim();
    const resolved = resolveManager(p, byId, skuUnique);

    if (resolved) {
      if (resolved.via === 'id') stats.matchById += 1;
      else stats.matchBySkuOnly += 1;
      stats.updates.push({
        id: p.id,
        sku: p.sku,
        manufacturer: resolved.manager,
        via: resolved.via,
      });
      stats.brandsInUpdates.set(
        resolved.manager,
        (stats.brandsInUpdates.get(resolved.manager) ?? 0) + 1,
      );
      continue;
    }

    if (sku && bySkuMulti.has(sku)) {
      stats.skuAmbiguousSkipped += 1;
      stats.conflicts += 1;
      if (stats.conflictSamples.length < 25) {
        stats.conflictSamples.push({
          type: 'sku_multiple_managers',
          id: pid,
          sku,
          managers: bySkuMulti.get(sku),
        });
      }
      continue;
    }

    stats.noMssqlMatch += 1;
  }

  return stats;
}

const ADMIN_EMAIL = 'dr.jewelry.korea@gmail.com';

/**
 * products: только GRANT SELECT для anon/authenticated; запись — через SECURITY DEFINER RPC.
 */
async function applyUpdates(supabase, updates) {
  let applied = 0;
  let skippedAlreadyFilled = 0;
  const errors = [];

  for (let i = 0; i < updates.length; i += 1) {
    const row = updates[i];
    const { data: current, error: readErr } = await supabase
      .from('products')
      .select('manufacturer')
      .eq('id', row.id)
      .maybeSingle();

    if (readErr) {
      errors.push({ id: row.id, message: readErr.message });
      continue;
    }
    if (!current || !isEmptyManufacturer(current.manufacturer)) {
      skippedAlreadyFilled += 1;
      continue;
    }

    const { data: rpcData, error: rpcErr } = await supabase.rpc(
      'admin_update_manual_product',
      {
        p_product_id: String(row.id),
        p_payload: { manufacturer: row.manufacturer },
        p_admin_email: ADMIN_EMAIL,
      },
    );

    if (rpcErr) {
      errors.push({ id: row.id, message: rpcErr.message });
      continue;
    }
    if (!rpcData?.ok) {
      errors.push({
        id: row.id,
        message: rpcData?.error || 'admin_update_manual_product failed',
      });
      continue;
    }
    applied += 1;

    if ((i + 1) % 100 === 0 || i + 1 === updates.length) {
      console.log(`[apply] ${i + 1}/${updates.length}`);
    }
  }

  return { applied, skippedAlreadyFilled, errors };
}

async function main() {
  requireEnv();

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let pool;
  try {
    pool = await sql.connect(MSSQL_CONFIG);
    console.log('[mssql] connected');

    const { byId, skuUnique, bySkuMulti, skuAmbiguousCount } =
      await loadMssqlMaps(pool);
    console.log(
      `[mssql] items with Manager: byId=${byId.size}, skuUnique=${skuUnique.size}, skuAmbiguous=${skuAmbiguousCount}`,
    );

    const products = await fetchAllProducts(supabase);
    console.log(`[supabase] products loaded: ${products.length}`);

    const distributionBefore = tallyDistribution(products);

    const stats = planUpdates(products, byId, skuUnique, bySkuMulti);

    const report = {
      mode: DRY_RUN ? 'dry-run' : 'apply',
      productsTotal: stats.productsTotal,
      manufacturerEmpty: stats.manufacturerEmpty,
      manufacturerFilled: stats.manufacturerFilled,
      safeBackfillReady: stats.updates.length,
      matchById: stats.matchById,
      matchBySkuOnly: stats.matchBySkuOnly,
      noMssqlMatch: stats.noMssqlMatch,
      skuAmbiguousSkipped: stats.skuAmbiguousSkipped,
      conflicts: stats.conflicts,
      conflictSamples: stats.conflictSamples,
      brandsToApply: [...stats.brandsInUpdates.entries()]
        .map(([brand, count]) => ({ brand, count }))
        .sort((a, b) => b.count - a.count),
      distributionBefore,
    };

    if (DRY_RUN) {
      const afterSim = products.map((p) => {
        if (!isEmptyManufacturer(p.manufacturer)) return p;
        const u = stats.updates.find((x) => x.id === p.id);
        return u ? { ...p, manufacturer: u.manufacturer } : p;
      });
      report.distributionAfterSimulated = tallyDistribution(afterSim);
      console.log(JSON.stringify(report, null, 2));
      return;
    }

    if (stats.conflicts > 0) {
      console.error(
        `[apply] отменено: conflicts=${stats.conflicts}. Сначала разберите conflictSamples.`,
      );
      console.log(JSON.stringify(report, null, 2));
      process.exit(2);
    }

    const applyResult = await applyUpdates(supabase, stats.updates);
    report.applyResult = applyResult;

    const productsAfter = await fetchAllProducts(supabase);
    report.distributionAfter = tallyDistribution(productsAfter);
    report.manufacturerEmptyAfter = productsAfter.filter((p) =>
      isEmptyManufacturer(p.manufacturer),
    ).length;

    console.log(JSON.stringify(report, null, 2));

    if (applyResult.errors.length) {
      process.exit(1);
    }
  } finally {
    if (pool) {
      try {
        await pool.close();
      } catch (_) {}
    }
  }
}

main().catch((err) => {
  console.error('backfill-manufacturer fatal:', err);
  process.exit(1);
});