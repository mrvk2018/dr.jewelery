/**
 * DrJaw (MSSQL) → Supabase public.products
 * Cron/server: npm run sync (polls sync_tasks; runs import only if sync_requested)
 *
 * Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
 */

require('dotenv').config();

const sql = require('mssql');
const ws = require('ws');
const { createClient } = require('@supabase/supabase-js');
const translate = require('google-translate-api-x');
const sharp = require('sharp');

/** Кириллица → латиница для путей Storage (как lib/core/utils/storage_sku_safe.dart). */
function transliterateCyrillicToLatin(input) {
  const multi = {
    щ: 'shch',
    Щ: 'Shch',
    ш: 'sh',
    Ш: 'Sh',
    ч: 'ch',
    Ч: 'Ch',
    ц: 'ts',
    Ц: 'Ts',
    х: 'kh',
    Х: 'Kh',
    ю: 'yu',
    Ю: 'Yu',
    я: 'ya',
    Я: 'Ya',
    ё: 'yo',
    Ё: 'Yo',
    ж: 'zh',
    Ж: 'Zh',
  };
  const single = {
    а: 'a',
    А: 'A',
    б: 'b',
    Б: 'B',
    в: 'v',
    В: 'V',
    г: 'g',
    Г: 'G',
    д: 'd',
    Д: 'D',
    е: 'e',
    Е: 'E',
    з: 'z',
    З: 'Z',
    и: 'i',
    И: 'I',
    й: 'y',
    Й: 'Y',
    к: 'k',
    К: 'K',
    л: 'l',
    Л: 'L',
    м: 'm',
    М: 'M',
    н: 'n',
    Н: 'N',
    о: 'o',
    О: 'O',
    п: 'p',
    П: 'P',
    р: 'r',
    Р: 'R',
    с: 's',
    С: 'S',
    т: 't',
    Т: 'T',
    у: 'u',
    У: 'U',
    ф: 'f',
    Ф: 'F',
    ы: 'y',
    Ы: 'Y',
    э: 'e',
    Э: 'E',
    ъ: '',
    Ъ: '',
    ь: '',
    Ь: '',
  };
  let out = '';
  for (const ch of String(input ?? '')) {
    out += multi[ch] ?? single[ch] ?? ch;
  }
  return out;
}

function safeStorageSku(sku) {
  const trimmed = String(sku ?? '').trim();
  if (!trimmed) return '';
  return transliterateCyrillicToLatin(trimmed).replace(/[^a-zA-Z0-9_.-]+/g, '_');
}

const PROGRESS_EVERY = Number(process.env.SYNC_PROGRESS_EVERY || 15);
const SYNC_LOG_EACH_ROW = process.env.SYNC_LOG_EACH_ROW === '1';

/** TCP/login к MSSQL (склад часто отвечает дольше 5 с). */
const MSSQL_CONNECT_TIMEOUT_MS = Number(
  process.env.MSSQL_CONNECT_TIMEOUT_MS ||
    process.env.MSSQL_TIMEOUT_MS ||
    30000,
);
/** SELECT каталога Items ⨝ Articuls. */
const MSSQL_QUERY_TIMEOUT_MS = Number(process.env.MSSQL_QUERY_TIMEOUT_MS || 60000);
/** BLOB Articuls.Image + articul_images — тяжёлые varbinary, склад отвечает медленно. */
const MSSQL_BLOB_TIMEOUT_MS = Number(process.env.MSSQL_BLOB_TIMEOUT_MS || 90000);
const MSSQL_RETRY_ATTEMPTS = Number(process.env.MSSQL_RETRY_ATTEMPTS || 3);
const MSSQL_RETRY_DELAY_MS = Number(process.env.MSSQL_RETRY_DELAY_MS || 2500);

const MSSQL_CONFIG = {
  server: process.env.MSSQL_HOST || '211.176.43.226',
  port: Number(process.env.MSSQL_PORT || 1433),
  user: process.env.MSSQL_USER || 'DrJ_Reader',
  password: process.env.MSSQL_PASSWORD || 'Read_only11!',
  database: process.env.MSSQL_DATABASE || 'DrJaw',
  connectionTimeout: MSSQL_CONNECT_TIMEOUT_MS,
  /** Верхняя граница для tedious; точные лимиты — request.timeout в каждом запросе. */
  requestTimeout: Math.max(MSSQL_BLOB_TIMEOUT_MS, MSSQL_QUERY_TIMEOUT_MS),
  options: {
    encrypt: false,
    trustServerCertificate: true,
  },
  pool: { max: 5, min: 0, idleTimeoutMillis: 30000 },
};

function sleepMs(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function isMssqlTimeoutError(err) {
  const msg = err instanceof Error ? err.message : String(err);
  return /MSSQL timeout after/i.test(msg) || /\bETIMEOUT\b/i.test(msg);
}

/**
 * Одна попытка MSSQL с Promise.race (если tedious завис ниже request.timeout).
 * @template T
 * @param {string} label
 * @param {(import('mssql').ConnectionPool) => Promise<T>} operation
 * @param {import('mssql').ConnectionPool | null} pool
 * @param {number} timeoutMs
 * @returns {Promise<T>}
 */
async function runMssqlWithTimeoutOnce(label, operation, pool, timeoutMs) {
  let timer;
  const timeoutPromise = new Promise((_, reject) => {
    timer = setTimeout(() => {
      reject(new Error(`${label}: MSSQL timeout after ${timeoutMs}ms`));
    }, timeoutMs);
  });
  try {
    return await Promise.race([operation(pool), timeoutPromise]);
  } finally {
    clearTimeout(timer);
  }
}

/**
 * MSSQL-операция с таймаутом и повторами при ETIMEOUT / обёртке Promise.race.
 * @template T
 * @param {string} label
 * @param {(import('mssql').ConnectionPool) => Promise<T>} operation
 * @param {import('mssql').ConnectionPool | null} pool
 * @param {number} [timeoutMs=MSSQL_QUERY_TIMEOUT_MS]
 * @param {number} [retryAttempts=1]
 * @returns {Promise<T>}
 */
async function runMssqlWithTimeout(
  label,
  operation,
  pool,
  timeoutMs = MSSQL_QUERY_TIMEOUT_MS,
  retryAttempts = 1,
) {
  const attempts = Math.max(1, retryAttempts);
  let lastError;
  for (let attempt = 1; attempt <= attempts; attempt += 1) {
    try {
      return await runMssqlWithTimeoutOnce(label, operation, pool, timeoutMs);
    } catch (err) {
      lastError = err;
      const canRetry = isMssqlTimeoutError(err) && attempt < attempts;
      if (!canRetry) throw err;
      console.warn(
        `[mssql] ${label}: timeout (попытка ${attempt}/${attempts}), ` +
          `повтор через ${MSSQL_RETRY_DELAY_MS}ms…`,
      );
      await sleepMs(MSSQL_RETRY_DELAY_MS);
    }
  }
  throw lastError;
}

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

const STORAGE_BUCKET = 'product-images';
const STORAGE_FOLDER = 'products';
/** Бизнес «В наличии»; в DrJaw фактически `InStock` (кириллица в БД не используется). */
const IN_STOCK_STATUSES = ['InStock', 'В наличии'];
const TARGET_LANGS = ['ko', 'kk', 'uz', 'en'];

/**
 * Строку целиком не обновляем из MSSQL и не удаляем в cleanup.
 * reserved — залог/checkout; sold — продажа; in_transfer — путь ICN↔ANS;
 * hidden — черновик/снят с витрины (как раньше).
 */
const SYNC_SKIP_STATUSES = new Set(['reserved', 'sold', 'hidden', 'in_transfer']);

/** PostgREST max rows per select; paginate with `.range()`. */
const SUPABASE_PAGE_SIZE = 1000;
/** Max ids per `.delete().in('id', chunk)` to stay within URL/filter limits. */
const DELETE_CHUNK_SIZE = 500;

/** Поля products для зеркальной сверки MSSQL ↔ Supabase. */
const MIRROR_PRODUCT_COLUMNS =
  'id, sku, stock_quantity, status, product_status, manual_return_lock, name, description, metal, metal_type, sale_price, old_price, ' +
  'discount_percent, category, insert, gem_inserts, icon_index, available_sizes, size_value, size_text, warehouse_attributes, ' +
  'weight_grams, image_url, images, store_location, manufacturer';

const MIRROR_SCALAR_KEYS = [
  'sku',
  'stock_quantity',
  'status',
  'name',
  'description',
  'metal',
  'metal_type',
  'sale_price',
  'old_price',
  'discount_percent',
  'category',
  'insert',
  'icon_index',
  'available_sizes',
  'warehouse_attributes',
  'weight_grams',
  'store_location',
];

/**
 * DrJaw Items.Mart → products.store_location (ICN / ANS).
 * @param {unknown} mart
 * @returns {'ICN'|'ANS'}
 */
function resolveStoreLocationFromMart(mart) {
  const raw = String(mart ?? '').trim();
  if (!raw) return 'ICN';
  const lower = raw.toLowerCase();
  if (
    raw === 'D.Y №2' ||
    lower.includes('№2') ||
    lower.includes('d.y') ||
    lower === 'ans' ||
    lower.includes('ансан')
  ) {
    return 'ANS';
  }
  return 'ICN';
}

const SYNC_TASK_ID = 'catalog_sync';

/** Кэш переводов: Type|Articul|Stones → name jsonb */
const translationCache = Object.create(null);

function requireEnv() {
  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error(
      'Задайте SUPABASE_URL и SUPABASE_SERVICE_ROLE_KEY в .env (service_role, только сервер).',
    );
  }
  if (!SUPABASE_URL.includes('.supabase.co')) {
    throw new Error(
      `SUPABASE_URL должен быть Project URL вида https://<ref>.supabase.co (сейчас: ${SUPABASE_URL})`,
    );
  }
}

function translationCacheKey(row) {
  const type = (row.Type || '').trim();
  const articul = (row.Articul || '').trim();
  const stones = (row.Stones || '').trim();
  return `${type}|${articul}|${stones}`;
}

function buildRussianTitle(row) {
  const type = (row.Type || '').trim();
  const articul = (row.Articul || '').trim();
  const stones = (row.Stones || '').trim();
  const stonesPart = stones ? ` с ${stones}` : '';
  return `${type} ${articul}${stonesPart}`.replace(/\s+/g, ' ').trim();
}

function parseGoldColorFromComment(comment) {
  const c = String(comment || '').toLowerCase();
  if (/красн/.test(c)) return 'красное';
  if (/бел/.test(c)) return 'белое';
  if (/ж[её]лт/.test(c)) return 'жёлтое';
  return null;
}

function isGoldMetall(metall) {
  const m = String(metall || '').toLowerCase();
  return /золот/.test(m) || /\b585\b/.test(m) || /\b750\b/.test(m);
}

function resolveMetalLabelForRow(row) {
  const base = String(row.Metall || '').trim() || '—';
  if (!isGoldMetall(base)) return base;
  const color = parseGoldColorFromComment(row.Comment);
  if (!color) return base;
  return `${base} ${color}`;
}

function isRateLimitError(err) {
  const message = (err && err.message) || String(err);
  return /too many requests/i.test(message) || err?.code === 429;
}

/** Fallback: артикул во все локали, чтобы upsert не сорвался. */
function fallbackNameFromArticul(row, russianTitle) {
  const articul = String(row.Articul || '').trim() || russianTitle;
  return {
    ru: articul,
    ko: articul,
    kk: articul,
    uz: articul,
    en: articul,
  };
}

/**
 * Перевод с защитой от rate limit: при Too Many Requests — Articul во все 5 языков.
 */
async function safeTranslate(row) {
  const russianTitle = buildRussianTitle(row);
  const cacheKey = translationCacheKey(row);
  if (translationCache[cacheKey]) {
    return {
      russianTitle,
      name: translationCache[cacheKey],
      fromCache: true,
      usedArticulFallback: false,
    };
  }

  const name = { ru: russianTitle };

  try {
    for (const lang of TARGET_LANGS) {
      try {
        const res = await translate(russianTitle, { from: 'ru', to: lang });
        name[lang] = res.text || russianTitle;
      } catch (err) {
        if (isRateLimitError(err)) {
          console.warn(
            `safeTranslate: Too Many Requests (${lang}) — Articul для всех языков, sku=${row.Articul}`,
          );
          const fallback = fallbackNameFromArticul(row, russianTitle);
          translationCache[cacheKey] = fallback;
          return {
            russianTitle,
            name: fallback,
            fromCache: false,
            usedArticulFallback: true,
          };
        }
        console.warn(`safeTranslate ${lang}:`, err.message);
        name[lang] = russianTitle;
      }
    }
    translationCache[cacheKey] = name;
    return {
      russianTitle,
      name,
      fromCache: false,
      usedArticulFallback: false,
    };
  } catch (err) {
    console.warn('safeTranslate fatal (fallback Articul):', err.message);
    const fallback = fallbackNameFromArticul(row, russianTitle);
    translationCache[cacheKey] = fallback;
    return {
      russianTitle,
      name: fallback,
      fromCache: false,
      usedArticulFallback: true,
    };
  }
}

async function getNameMapForRow(row) {
  return safeTranslate(row);
}

function mapWarehouseStatus(mssqlStatus) {
  const normalized = (mssqlStatus || '').trim();
  if (IN_STOCK_STATUSES.includes(normalized)) {
    return { status: 'active', stock_quantity: 1 };
  }
  return { status: 'hidden', stock_quantity: 0 };
}

/** reserved / sold / in_transfer / ручной возврат: склад не меняет status. */
function isSyncStatusLocked(existing) {
  if (!existing) return false;
  const status = String(existing.status || '');
  if (status === 'reserved' || status === 'sold' || status === 'in_transfer') return true;
  return existing.manual_return_lock === true;
}

function isManualReturnProtected(existing) {
  return isSyncStatusLocked(existing);
}

/** Не отдавать в upsert status active/hidden поверх защищённой строки. */
function preserveManualReturnScalars(scalars, existing) {
  if (!isSyncStatusLocked(existing)) return scalars;
  const out = { ...scalars };
  out.status = existing.status;
  out.stock_quantity = existing.stock_quantity;
  if (existing.store_location != null && String(existing.store_location).trim() !== '') {
    out.store_location = existing.store_location;
  }
  if (existing.product_status != null && String(existing.product_status).trim() !== '') {
    out.product_status = existing.product_status;
  }
  return out;
}

/** Не затирать insert/gem_inserts, если витрина уже отличается от Items.Stones. */
function preserveAdminEditedInsert(scalars, existing) {
  if (!existing) return scalars;
  const mssqlStones = String(scalars.insert ?? '').trim();
  const supInsert = String(existing.insert ?? '').trim();
  const supGems = String(existing.gem_inserts ?? '').trim();
  const curated = (supGems || supInsert).trim();
  if (!curated || curated === '—' || curated === '-') return scalars;
  if (curated.toLowerCase() === mssqlStones.toLowerCase()) return scalars;
  const out = { ...scalars };
  out.insert = supInsert || curated;
  return out;
}

/** Не затирать size_text / диапазон, заданный вручную в админке. */
function preserveAdminEditedSize(scalars, existing) {
  if (!existing) return scalars;
  const sizeText = String(existing.size_text ?? '').trim();
  if (!sizeText) return scalars;
  const out = { ...scalars };
  out.size_text = existing.size_text;
  out.size_value = existing.size_value;
  out.available_sizes = existing.available_sizes;
  return out;
}

const WA_ADMIN_EDITED_IMAGES = 'admin_edited_images';

/** Галерея изменена в админке (RPC admin_set_product_gallery_slots). */
function hasAdminEditedImages(existing) {
  if (!existing || !existing.warehouse_attributes) return false;
  const flag = existing.warehouse_attributes[WA_ADMIN_EDITED_IMAGES];
  if (flag === true) return true;
  return String(flag || '').toLowerCase() === 'true';
}

/** DrJaw Items.Manager → products.manufacturer только если в Supabase пусто. */
function applyManufacturerIfEmpty(scalars, row, existing) {
  const fromMssql = String(row.Manager ?? '').trim();
  if (!fromMssql) return scalars;

  const out = { ...scalars };
  if (!existing) {
    out.manufacturer = fromMssql;
    return out;
  }

  const current = String(existing.manufacturer ?? '').trim();
  if (!current) {
    out.manufacturer = fromMssql;
  }
  return out;
}

function parseSizeArray(sizeValue) {
  if (sizeValue === null || sizeValue === undefined || sizeValue === '') {
    return [];
  }
  const n = parseFloat(String(sizeValue).replace(',', '.'));
  if (Number.isNaN(n)) return [];
  return [n];
}

function parseWeight(weightValue) {
  if (weightValue === null || weightValue === undefined || weightValue === '') {
    return null;
  }
  const n = parseFloat(String(weightValue).replace(',', '.'));
  return Number.isNaN(n) ? null : n;
}

function parsePriceKrw(priceValue) {
  const n = Math.round(Number(priceValue));
  return Number.isFinite(n) && n >= 0 ? n : 0;
}

const JEWELRY_TYPE_KEYWORDS = [
  'Кольцо',
  'Серьги',
  'Подвеска',
  'Цепь',
  'Браслет',
  'Брошь',
  'Колье',
];

const ACCESSORIES_TYPE_KEYWORDS = [
  'Коробочка',
  'Футляр',
  'Проставки',
  'Икона',
  'Упаковка',
  'Пакет',
];

function typeMatchesKeyword(typeRaw, keyword) {
  const type = String(typeRaw || '').trim();
  if (!type) return false;
  return type === keyword || type.includes(keyword);
}

function resolveMenuTypeFromItemType(typeRaw) {
  const type = String(typeRaw || '').trim();
  if (!type) return 'jewelry';

  if (ACCESSORIES_TYPE_KEYWORDS.some((kw) => typeMatchesKeyword(type, kw))) {
    return 'accessories';
  }
  if (JEWELRY_TYPE_KEYWORDS.some((kw) => typeMatchesKeyword(type, kw))) {
    return 'jewelry';
  }
  return 'jewelry';
}

/** Отпечатки BLOB/Storage в warehouse_attributes (сверка без смены URL). */
const WA_IMAGE_SLOT_MSSQL_BYTES = 'image_slot_mssql_bytes';
const WA_IMAGE_SLOT_STORAGE_BYTES = 'image_slot_storage_bytes';
const WA_IMAGE_FINGERPRINTS_AT = 'image_fingerprints_synced_at';

/** Сборка warehouse_attributes: существующие ключи сохраняются, menu_type добавляется/обновляется. */
function buildWarehouseAttributes(row, extra = {}) {
  const base = {
    original_mart: row.Mart != null ? String(row.Mart) : null,
    ...extra,
  };
  return {
    ...base,
    menu_type: resolveMenuTypeFromItemType(row.Type),
  };
}

function warehouseAttributesForScalarCompare(attrs) {
  if (!attrs || typeof attrs !== 'object') return attrs;
  const copy = { ...attrs };
  delete copy[WA_IMAGE_SLOT_MSSQL_BYTES];
  delete copy[WA_IMAGE_SLOT_STORAGE_BYTES];
  delete copy[WA_IMAGE_FINGERPRINTS_AT];
  delete copy[WA_ADMIN_EDITED_IMAGES];
  return copy;
}

/** Размеры BLOB со склада (MSSQL varbinary) по слотам 0..3. */
function slotMssqlByteSizes(slots) {
  const sizes = [0, 0, 0, 0];
  for (let i = 0; i < Math.min(slots.length, sizes.length); i += 1) {
    const buf = slots[i];
    sizes[i] = buf && Buffer.isBuffer(buf) ? buf.length : 0;
  }
  return sizes;
}

function readStoredByteArray(warehouseAttributes, key) {
  const wa = warehouseAttributes || {};
  const arr = wa[key];
  if (!Array.isArray(arr)) return null;
  return arr.map((n) => Number(n) || 0);
}

function byteSizeArraysEqual(a, b) {
  if (!a || !b || a.length !== b.length) return false;
  for (let i = 0; i < a.length; i += 1) {
    if (Number(a[i]) !== Number(b[i])) return false;
  }
  return true;
}

function mergeWarehouseImageFingerprints(row, mssqlBytes, storageBytes, existing = null) {
  const extra = {
    [WA_IMAGE_SLOT_MSSQL_BYTES]: mssqlBytes,
    [WA_IMAGE_SLOT_STORAGE_BYTES]: storageBytes,
    [WA_IMAGE_FINGERPRINTS_AT]: new Date().toISOString(),
  };
  if (existing && hasAdminEditedImages(existing)) {
    extra[WA_ADMIN_EDITED_IMAGES] = true;
    const wa = existing.warehouse_attributes || {};
    if (Array.isArray(wa[WA_IMAGE_SLOT_MSSQL_BYTES])) {
      extra[WA_IMAGE_SLOT_MSSQL_BYTES] = wa[WA_IMAGE_SLOT_MSSQL_BYTES];
    }
    if (Array.isArray(wa[WA_IMAGE_SLOT_STORAGE_BYTES])) {
      extra[WA_IMAGE_SLOT_STORAGE_BYTES] = wa[WA_IMAGE_SLOT_STORAGE_BYTES];
    }
  }
  const built = buildWarehouseAttributes(row, extra);
  if (existing?.warehouse_attributes && typeof existing.warehouse_attributes === 'object') {
    return { ...existing.warehouse_attributes, ...built };
  }
  return built;
}

function logProgress(processed, total, photosUploaded, skippedProtected) {
  console.log(
    `[Синхронизация] Обработано: ${processed} из ${total} товаров... ` +
      `Загружено фото: ${photosUploaded}... Пропущено (защищённые статусы): ${skippedProtected}`,
  );
}

/** Суффиксы Storage: image1 → .webp, image2 → _1.webp, … */
const ARTICUL_IMAGE_SLOT_SUFFIXES = ['', '_1', '_2', '_3'];
const PRODUCT_IMAGE_MAX_SIDE_PX = 1600;
const PRODUCT_IMAGE_WEBP_QUALITY = 85;

function mssqlVarbinaryToBuffer(value) {
  if (value === null || value === undefined) return null;
  const buf = Buffer.isBuffer(value) ? value : Buffer.from(value);
  return buf.length > 0 ? buf : null;
}

/**
 * Все BLOB артикула: Articuls.Image + articul_images.image2..image4.
 * @returns {Promise<{ image1: Buffer|null, image2: Buffer|null, image3: Buffer|null, image4: Buffer|null, slots: (Buffer|null)[] }>}
 */
async function fetchArticulImageBuffers(pool, articul) {
  const empty = {
    image1: null,
    image2: null,
    image3: null,
    image4: null,
    slots: [null, null, null, null],
  };

  return runMssqlWithTimeout(
    `fetchArticulImageBuffers(${articul})`,
    async (activePool) => {
      const request = activePool.request();
      request.timeout = MSSQL_BLOB_TIMEOUT_MS;
      const result = await request
        .input('articul', sql.NVarChar, articul)
        .query(`
      SELECT TOP 1
        a.Image AS image1,
        ai.image2,
        ai.image3,
        ai.image4
      FROM dbo.Articuls AS a
      LEFT JOIN dbo.articul_images AS ai ON a.Articul = ai.articul
      WHERE a.Articul = @articul
    `);
      const row = result.recordset?.[0];
      if (!row) return empty;

      const image1 = mssqlVarbinaryToBuffer(row.image1);
      const image2 = mssqlVarbinaryToBuffer(row.image2);
      const image3 = mssqlVarbinaryToBuffer(row.image3);
      const image4 = mssqlVarbinaryToBuffer(row.image4);
      return {
        image1,
        image2,
        image3,
        image4,
        slots: [image1, image2, image3, image4],
      };
    },
    pool,
    MSSQL_BLOB_TIMEOUT_MS,
    MSSQL_RETRY_ATTEMPTS,
  );
}

/**
 * BLOB со склада → WebP (resize + quality) перед Storage.
 * @param {Buffer} imageBuffer
 * @returns {Promise<Buffer|null>}
 */
async function optimizeProductImageBuffer(imageBuffer, logContext = {}) {
  const blobBytes = imageBuffer?.length ?? 0;
  try {
    return await sharp(imageBuffer)
      .resize(PRODUCT_IMAGE_MAX_SIDE_PX, PRODUCT_IMAGE_MAX_SIDE_PX, {
        fit: 'inside',
        withoutEnlargement: true,
      })
      .webp({ quality: PRODUCT_IMAGE_WEBP_QUALITY })
      .toBuffer();
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error(
      `[sync:image] sharp failed sku=${logContext.sku ?? '?'} slot=${logContext.slotIndex ?? '?'} ` +
        `productId=${logContext.productId ?? '?'} blobBytes=${blobBytes}: ${message}`,
    );
    return null;
  }
}

/**
 * @param {number} slotIndex 0..3 → .webp, _1.webp, _2.webp, _3.webp
 * @param {number} [cacheVersion] общий ?v= для всех кадров одного upsert
 */
async function uploadArticulImageSlot(
  supabase,
  articul,
  imageBuffer,
  slotIndex,
  cacheVersion = Date.now(),
  logContext = {},
) {
  const sku = String(articul || '').trim();
  const ctx = { sku, slotIndex, productId: logContext.productId ?? '?' };

  if (!imageBuffer || !Buffer.isBuffer(imageBuffer) || imageBuffer.length === 0) {
    console.error(
      `[sync:image] empty blob sku=${sku} slot=${slotIndex} productId=${ctx.productId}`,
    );
    return null;
  }

  const optimizedBuffer = await optimizeProductImageBuffer(imageBuffer, ctx);
  if (!optimizedBuffer || optimizedBuffer.length === 0) {
    console.error(
      `[sync:image] optimize returned empty sku=${sku} slot=${slotIndex} ` +
        `productId=${ctx.productId} blobBytes=${imageBuffer.length}`,
    );
    return null;
  }

  const safeArticul = safeStorageSku(sku);
  if (safeArticul !== sku) {
    console.warn(
      `[sync:image] sku sanitized for storage: "${sku}" → "${safeArticul}" slot=${slotIndex}`,
    );
  }
  const suffix =
    ARTICUL_IMAGE_SLOT_SUFFIXES[slotIndex] ??
    `_${Math.max(0, slotIndex)}`;
  const objectPath = `${STORAGE_FOLDER}/${safeArticul}${suffix}.webp`;
  const { error: uploadError } = await supabase.storage
    .from(STORAGE_BUCKET)
    .upload(objectPath, optimizedBuffer, {
      contentType: 'image/webp',
      upsert: true,
    });
  if (uploadError) {
    console.error(
      `[sync:image] storage upload failed sku=${sku} slot=${slotIndex} path=${objectPath} ` +
        `productId=${ctx.productId}: ${uploadError.message}`,
    );
    return null;
  }
  const { data } = supabase.storage.from(STORAGE_BUCKET).getPublicUrl(objectPath);
  const publicUrl = data.publicUrl?.trim();
  if (!publicUrl) {
    console.error(
      `[sync:image] no public URL sku=${sku} slot=${slotIndex} path=${objectPath} ` +
        `productId=${ctx.productId}`,
    );
    return null;
  }
  return {
    url: `${publicUrl}?v=${cacheVersion}`,
    mssqlSourceBytes: imageBuffer.length,
    storageBytes: optimizedBuffer.length,
  };
}

async function fetchDrJawRows(pool) {
  return runMssqlWithTimeout('fetchDrJawRows', async (activePool) => {
    const request = activePool.request();
    request.timeout = MSSQL_QUERY_TIMEOUT_MS;
    const result = await request
      .input('inStockEn', sql.NVarChar, 'InStock')
      .input('inStockRu', sql.NVarChar, 'В наличии')
      .query(`
    SELECT
      i.Id,
      i.Articul,
      i.Price,
      i.Weight,
      i.Size,
      i.Stones,
      i.Status,
      i.Mart,
      i.Manager,
      i.Comment,
      a.Type,
      a.Metall
    FROM Items AS i
    INNER JOIN Articuls AS a ON i.Articul = a.Articul
    WHERE i.Status IN (@inStockEn, @inStockRu)
  `);
    return result.recordset || [];
  }, pool);
}

/**
 * @param {import('@supabase/supabase-js').SupabaseClient} supabase
 * @param {string} columns — аргумент `.select()`, напр. `'id, status'`
 * @param {string | null} [statusFilter] — если задан, `.eq('status', statusFilter)`
 * @returns {Promise<Record<string, unknown>[]>}
 */
async function fetchAllProducts(supabase, columns, statusFilter = null) {
  const all = [];
  let from = 0;
  let page = 0;

  for (;;) {
    page += 1;
    const to = from + SUPABASE_PAGE_SIZE - 1;
    let query = supabase
      .from('products')
      .select(columns)
      .order('id', { ascending: true })
      .range(from, to);

    if (statusFilter != null) {
      query = query.eq('status', statusFilter);
    }

    const { data, error } = await query;
    if (error) {
      console.error(
        `[sync:fetch] page=${page} range=${from}-${to} statusFilter=${statusFilter ?? 'all'} failed:`,
        error.message,
      );
      throw error;
    }
    if (!data || data.length === 0) {
      console.log(
        `[sync:fetch] page=${page} range=${from}-${to} empty — done, total=${all.length}`,
      );
      break;
    }

    all.push(...data);
    console.log(
      `[sync:fetch] page=${page} range=${from}-${to} got=${data.length} cumulative=${all.length}`,
    );

    if (data.length < SUPABASE_PAGE_SIZE) break;
    from += SUPABASE_PAGE_SIZE;
  }

  if (all.length > 0 && all.length % SUPABASE_PAGE_SIZE === 0) {
    console.warn(
      `[sync:fetch] row count ${all.length} is an exact multiple of page size ${SUPABASE_PAGE_SIZE} — ` +
        'verify pagination did not truncate (expect one more empty page).',
    );
  }

  return all;
}

async function fetchSupabaseProductMap(supabase) {
  const rows = await fetchAllProducts(supabase, MIRROR_PRODUCT_COLUMNS);
  console.log(`[sync:mirror] Supabase products loaded: ${rows.length}`);

  const byId = new Map();
  const statusMap = new Map();
  const manualReturnLockById = new Map();
  for (const row of rows) {
    const id = String(row.id);
    byId.set(id, row);
    statusMap.set(id, row.status);
    manualReturnLockById.set(id, row.manual_return_lock === true);
  }
  return { byId, statusMap, manualReturnLockById };
}

function stripUrlCacheBuster(url) {
  const s = String(url || '').trim();
  if (!s) return '';
  const q = s.indexOf('?');
  return q >= 0 ? s.slice(0, q) : s;
}

function normalizeJsonValue(value) {
  if (value === null || value === undefined) return null;
  if (Array.isArray(value)) return value.map(normalizeJsonValue);
  if (typeof value === 'object') {
    const sorted = {};
    for (const key of Object.keys(value).sort()) {
      sorted[key] = normalizeJsonValue(value[key]);
    }
    return sorted;
  }
  return value;
}

function stableJson(value) {
  return JSON.stringify(normalizeJsonValue(value));
}

function normalizeWeightForCompare(weightValue) {
  const n = parseWeight(weightValue);
  return n === null ? null : n;
}

function imagesComparableJson(imageUrl, images) {
  let list = [];
  if (Array.isArray(images) && images.length > 0) {
    list = images.map((u) => stripUrlCacheBuster(u)).filter((u) => u.length > 0);
  } else if (imageUrl) {
    const stripped = stripUrlCacheBuster(imageUrl);
    if (stripped) list = [stripped];
  }
  return JSON.stringify(list);
}

function storagePublicUrlBase(supabase, articul, slotIndex) {
  const safeArticul = safeStorageSku(articul);
  const suffix =
    ARTICUL_IMAGE_SLOT_SUFFIXES[slotIndex] ??
    `_${Math.max(0, slotIndex)}`;
  const objectPath = `${STORAGE_FOLDER}/${safeArticul}${suffix}.webp`;
  const { data } = supabase.storage.from(STORAGE_BUCKET).getPublicUrl(objectPath);
  return data.publicUrl?.trim() || '';
}

function expectedImageUrlsFromSlots(supabase, sku, slots) {
  const urls = [];
  for (let slot = 0; slot < slots.length; slot += 1) {
    if (!slots[slot]) continue;
    const base = storagePublicUrlBase(supabase, sku, slot);
    if (base) urls.push(base);
  }
  return urls;
}

function mirrorImageUrlsMatch(supabase, sku, slots, existingRow) {
  const expectedJson = JSON.stringify(expectedImageUrlsFromSlots(supabase, sku, slots));
  const existingJson = imagesComparableJson(existingRow.image_url, existingRow.images);
  return expectedJson === existingJson;
}

/**
 * Сверка отпечатков: размер BLOB varbinary на складе (байты) vs сохранённый в warehouse_attributes.
 * @returns {{ match: boolean, mssqlMismatch: boolean }}
 */
function mirrorImageFingerprintsMatch(slots, existingRow) {
  const desiredMssql = slotMssqlByteSizes(slots);
  const storedMssql = readStoredByteArray(
    existingRow?.warehouse_attributes,
    WA_IMAGE_SLOT_MSSQL_BYTES,
  );

  const mssqlMismatch =
    storedMssql === null || !byteSizeArraysEqual(desiredMssql, storedMssql);

  return {
    match: !mssqlMismatch,
    mssqlMismatch,
  };
}

function mirrorScalarsMatch(desiredScalars, supabaseRow) {
  for (const key of MIRROR_SCALAR_KEYS) {
    const desired = desiredScalars[key];
    const existing = supabaseRow[key];

    if (key === 'weight_grams') {
      if (normalizeWeightForCompare(desired) !== normalizeWeightForCompare(existing)) {
        return false;
      }
      continue;
    }

    if (
      key === 'name' ||
      key === 'description' ||
      key === 'available_sizes'
    ) {
      if (stableJson(desired) !== stableJson(existing)) return false;
      continue;
    }

    if (key === 'warehouse_attributes') {
      const desiredWa = warehouseAttributesForScalarCompare(desired);
      const existingWa = warehouseAttributesForScalarCompare(existing);
      if (stableJson(desiredWa) !== stableJson(existingWa)) return false;
      continue;
    }

    if (key === 'sale_price' || key === 'old_price' || key === 'discount_percent' || key === 'stock_quantity' || key === 'icon_index') {
      if (Number(desired) !== Number(existing)) return false;
      continue;
    }

    if (String(desired ?? '') !== String(existing ?? '')) return false;
  }
  return true;
}

async function buildDesiredScalarsForRow(row) {
  const { russianTitle, name, fromCache } = await getNameMapForRow(row);
  const { status, stock_quantity } = mapWarehouseStatus(row.Status);
  const salePrice = parsePriceKrw(row.Price);

  const scalars = {
    sku: String(row.Articul || '').trim(),
    stock_quantity,
    status,
    name,
    description: {
      ru: russianTitle,
      ko: name.ko,
      kk: name.kk,
      uz: name.uz,
      en: name.en,
    },
    metal: resolveMetalLabelForRow(row),
    metal_type: resolveMetalLabelForRow(row),
    sale_price: salePrice,
    old_price: salePrice,
    discount_percent: 0,
    category: String(row.Type || '').trim() || 'Изделие',
    insert: String(row.Stones || '').trim() || '—',
    icon_index: 0,
    available_sizes: parseSizeArray(row.Size),
    warehouse_attributes: buildWarehouseAttributes(row),
    weight_grams: parseWeight(row.Weight),
    store_location: resolveStoreLocationFromMart(row.Mart),
  };

  return { scalars, fromCache };
}

async function getArticulSlotsCached(pool, sku, slotsCache) {
  if (slotsCache.has(sku)) return slotsCache.get(sku);
  const { slots } = await fetchArticulImageBuffers(pool, sku);
  slotsCache.set(sku, slots);
  return slots;
}

/**
 * @returns {Promise<{ imageUrls: string[], mssqlBytes: number[], storageBytes: number[] }>}
 */
async function uploadImageUrlsFromSlots(supabase, sku, slots, logContext = {}) {
  const imageUrls = [];
  const mssqlBytes = [0, 0, 0, 0];
  const storageBytes = [0, 0, 0, 0];
  const cacheVersion = Date.now();
  let expectedSlots = 0;
  let failedSlots = 0;

  for (let slot = 0; slot < slots.length; slot += 1) {
    const imageBuffer = slots[slot];
    if (!imageBuffer) continue;
    expectedSlots += 1;
    const uploaded = await uploadArticulImageSlot(
      supabase,
      sku,
      imageBuffer,
      slot,
      cacheVersion,
      logContext,
    );
    if (uploaded?.url) {
      imageUrls.push(uploaded.url);
      mssqlBytes[slot] = uploaded.mssqlSourceBytes;
      storageBytes[slot] = uploaded.storageBytes;
    } else {
      failedSlots += 1;
    }
  }

  if (expectedSlots > 0 && failedSlots > 0) {
    console.error(
      `[sync:image] partial upload sku=${sku} productId=${logContext.productId ?? '?'} ` +
        `ok=${imageUrls.length}/${expectedSlots} failedSlots=${failedSlots}`,
    );
  }

  return { imageUrls, mssqlBytes, storageBytes, expectedSlots, failedSlots };
}

/**
 * Повторная проверка прямо перед upsert: бронь могла появиться,
 * пока качались фото. reserved/sold/in_transfer — строка целиком не пишется.
 * manual_return_lock — пишем цены/фото, но status/stock остаются как в Supabase.
 */
async function stripProtectedUpserts(supabase, payloads) {
  if (payloads.length === 0) return payloads;
  const fresh = new Map();
  const ids = payloads.map((row) => String(row.id)).filter((id) => id && id !== 'undefined');
  for (let i = 0; i < ids.length; i += DELETE_CHUNK_SIZE) {
    const chunk = ids.slice(i, i + DELETE_CHUNK_SIZE);
    const { data, error } = await supabase
      .from('products')
      .select('id, status, stock_quantity, product_status, store_location, manual_return_lock')
      .in('id', chunk);
    if (error) throw error;
    for (const row of data || []) fresh.set(String(row.id), row);
  }

  let dropped = 0;
  let statusLocked = 0;
  const kept = [];
  for (const payload of payloads) {
    const row = fresh.get(String(payload.id));
    if (!row) {
      kept.push(payload);
      continue;
    }
    const status = String(row.status || '');
    if (status === 'reserved' || status === 'sold' || status === 'in_transfer') {
      dropped += 1;
      console.warn(
        `[sync:skip-protected] id=${row.id} status=${status} — not updated from MSSQL`,
      );
      continue;
    }
    if (row.manual_return_lock === true) {
      statusLocked += 1;
      const locked = {
        ...payload,
        status: row.status,
        stock_quantity: row.stock_quantity,
      };
      if (row.store_location != null && String(row.store_location).trim() !== '') {
        locked.store_location = row.store_location;
      }
      if (row.product_status != null && String(row.product_status).trim() !== '') {
        locked.product_status = row.product_status;
      }
      kept.push(locked);
      continue;
    }
    kept.push(payload);
  }
  if (dropped > 0 || statusLocked > 0) {
    console.warn(
      `[sync:skip-protected] pre-upsert dropped=${dropped} status_locked=${statusLocked}`,
    );
  }
  return kept;
}

async function upsertProductsInChunks(supabase, payloads) {
  const safePayloads = await stripProtectedUpserts(supabase, payloads);
  if (safePayloads.length === 0) return 0;

  const totalChunks = Math.ceil(safePayloads.length / DELETE_CHUNK_SIZE);
  for (let i = 0; i < safePayloads.length; i += DELETE_CHUNK_SIZE) {
    const chunk = safePayloads.slice(i, i + DELETE_CHUNK_SIZE);
    const chunkIndex = Math.floor(i / DELETE_CHUNK_SIZE) + 1;
    const { error } = await supabase.from('products').upsert(chunk, {
      onConflict: 'id',
    });
    if (error) throw error;
    console.log(
      `[sync:mirror] upsert chunk ${chunkIndex}/${totalChunks}: ${chunk.length} rows`,
    );
  }
  return safePayloads.length;
}

async function syncProducts(supabase, pool, allInStockRows, rowsToProcess) {
  const { byId: supabaseById, statusMap, manualReturnLockById } =
    await fetchSupabaseProductMap(supabase);
  const mssqlIds = new Set(
    allInStockRows
      .map((row) => String(row.Id))
      .filter((id) => id && id !== 'undefined'),
  );

  const toInsert = [];
  const toUpdate = [];
  let skippedIdentical = 0;
  let skippedProtected = 0;
  let rowErrors = 0;
  let photosUploaded = 0;
  let photosReuploadedDueToSize = 0;
  let translationApiCalls = 0;
  const total = rowsToProcess.length;
  const articulSlotsCache = new Map();
  const skippedProtectedDetails = [];

  for (let index = 0; index < rowsToProcess.length; index += 1) {
    const row = rowsToProcess[index];
    const id = String(row.Id);
    const sku = String(row.Articul || '').trim();
    if (!id || !sku) continue;

    if (SYNC_SKIP_STATUSES.has(statusMap.get(id))) {
      skippedProtected += 1;
      skippedProtectedDetails.push({ id, sku, status: statusMap.get(id) });
      console.warn(
        `[sync:skip-protected] id=${id} sku=${sku} status=${statusMap.get(id)} — not updated from MSSQL`,
      );
      continue;
    }

    try {
      let { scalars, fromCache } = await buildDesiredScalarsForRow(row);
      if (!fromCache) translationApiCalls += 1;

      const existing = supabaseById.get(id);
      scalars = preserveManualReturnScalars(scalars, existing);
      scalars = preserveAdminEditedInsert(scalars, existing);
      scalars = preserveAdminEditedSize(scalars, existing);
      scalars = applyManufacturerIfEmpty(scalars, row, existing);
      const adminImagesLocked = hasAdminEditedImages(existing);
      const isNew = !existing;
      const manufacturerBackfill =
        existing != null &&
        String(scalars.manufacturer ?? '').trim() !== '' &&
        String(existing.manufacturer ?? '').trim() === '';

      let scalarsMatch = false;
      let imagesMatch = false;
      let fingerprintMismatch = false;
      let slots = null;

      if (!isNew) {
        scalarsMatch = mirrorScalarsMatch(scalars, existing);
        slots = await getArticulSlotsCached(pool, sku, articulSlotsCache);
        const urlsMatch = mirrorImageUrlsMatch(supabase, sku, slots, existing);
        const fingerprints = mirrorImageFingerprintsMatch(slots, existing);
        fingerprintMismatch = !fingerprints.match;
        imagesMatch = urlsMatch && fingerprints.match;
        if (adminImagesLocked) {
          imagesMatch = true;
        }
      }

      if (!isNew && scalarsMatch && imagesMatch && !manufacturerBackfill) {
        skippedIdentical += 1;
        if (SYNC_LOG_EACH_ROW) {
          console.log(`[sync:mirror skip] id=${id} sku=${sku} (identical)`);
        }
      } else {
        let imageUrls = [];
        let mssqlByteSizes = slotMssqlByteSizes(slots ?? []);
        let storageByteSizes = readStoredByteArray(
          existing?.warehouse_attributes,
          WA_IMAGE_SLOT_STORAGE_BYTES,
        ) ?? [0, 0, 0, 0];
        let needUploadImages = (isNew || !imagesMatch) && !adminImagesLocked;

        if (needUploadImages) {
          try {
            slots = slots ?? (await getArticulSlotsCached(pool, sku, articulSlotsCache));
            mssqlByteSizes = slotMssqlByteSizes(slots);
            const uploaded = await uploadImageUrlsFromSlots(supabase, sku, slots, {
              productId: id,
            });
            imageUrls = uploaded.imageUrls;
            mssqlByteSizes = uploaded.mssqlBytes;
            storageByteSizes = uploaded.storageBytes;
            photosUploaded += imageUrls.length;
            if (!isNew && fingerprintMismatch) {
              photosReuploadedDueToSize += imageUrls.length;
            }
            if (uploaded.expectedSlots > 0 && uploaded.failedSlots > 0) {
              rowErrors += 1;
            }
          } catch (imageErr) {
            rowErrors += 1;
            const imageMessage =
              imageErr instanceof Error ? imageErr.message : String(imageErr);
            console.error(
              `[sync:image] fatal id=${id} sku=${sku}: ${imageMessage}`,
              imageErr instanceof Error ? imageErr.stack : '',
            );
            if (!isNew && existing) {
              imageUrls = Array.isArray(existing.images)
                ? [...existing.images]
                : existing.image_url
                  ? [existing.image_url]
                  : [];
            }
          }
        } else if (existing) {
          imageUrls = Array.isArray(existing.images)
            ? existing.images.map((u) => String(u))
            : existing.image_url
              ? [String(existing.image_url)]
              : [];
          mssqlByteSizes = slotMssqlByteSizes(
            slots ?? (await getArticulSlotsCached(pool, sku, articulSlotsCache)),
          );
        }

        const payload = {
          id,
          ...scalars,
          warehouse_attributes: mergeWarehouseImageFingerprints(
            row,
            mssqlByteSizes,
            storageByteSizes,
            existing,
          ),
        };

        if (adminImagesLocked && existing) {
          if (existing.image_url != null) {
            payload.image_url = existing.image_url;
          }
          if (Array.isArray(existing.images) && existing.images.length > 0) {
            payload.images = existing.images;
          } else if (existing.image_url) {
            payload.images = [existing.image_url];
          }
        } else if (imageUrls.length > 0) {
          payload.image_url = imageUrls[0];
          payload.images = imageUrls;
        } else if (needUploadImages && slots) {
          const blobCount = slots.filter((b) => b && Buffer.isBuffer(b) && b.length > 0).length;
          if (blobCount > 0) {
            console.error(
              `[sync:image] upsert without images id=${id} sku=${sku} — ` +
                `${blobCount} MSSQL blob(s) but 0 URLs (check errors above)`,
            );
            rowErrors += 1;
          }
        }

        if (isNew) toInsert.push(payload);
        else toUpdate.push(payload);

        if (SYNC_LOG_EACH_ROW) {
          console.log(
            `[sync:mirror ${isNew ? 'insert' : 'update'}] ${index + 1}/${total} ` +
              `id=${id} sku=${sku} webp_slots=${imageUrls.length}`,
          );
        }
      }
    } catch (err) {
      rowErrors += 1;
      const message = err instanceof Error ? err.message : String(err);
      console.error(
        `[sync row skip] id=${id} sku=${sku}: ${message}`,
        err instanceof Error ? err.stack : '',
      );
    }

    const processed = index + 1;
    if (processed % PROGRESS_EVERY === 0 || processed === total) {
      logProgress(processed, total, photosUploaded, skippedProtected);
    }
  }

  const upsertPayloads = [...toInsert, ...toUpdate];
  const upsertedCount = await upsertProductsInChunks(supabase, upsertPayloads);

  if (rowErrors > 0) {
    console.warn(`[sync] строк с ошибками (пропущено): ${rowErrors}`);
  }
  if (skippedProtectedDetails.length > 0) {
    console.warn(
      `[sync:skip-protected] total=${skippedProtectedDetails.length}: ` +
        skippedProtectedDetails.map((r) => `${r.sku}(${r.status})`).join(', '),
    );
  }

  const mirrorStats = {
    mssqlTotal: mssqlIds.size,
    toUpdate: toUpdate.length,
    toInsert: toInsert.length,
    skippedIdentical,
    photosReuploadedDueToSize,
  };

  return {
    mssqlIds,
    upserted: upsertedCount,
    skippedProtected,
    rowErrors,
    photosUploaded,
    translationApiCalls,
    cacheSize: Object.keys(translationCache).length,
    statusMap,
    manualReturnLockById,
    mirrorStats,
  };
}

async function cleanupRemovedFromMssql(supabase, mssqlIds, statusMap, manualReturnLockById) {
  const toDelete = [];
  for (const [id, status] of statusMap) {
    const sid = String(id);
    if (mssqlIds.has(sid)) continue;
    if (SYNC_SKIP_STATUSES.has(status)) continue;
    if (manualReturnLockById?.get(sid) === true) continue;
    toDelete.push(sid);
  }

  if (toDelete.length === 0) {
    console.log('[cleanup] ghosts to delete: 0');
    return 0;
  }

  const totalChunks = Math.ceil(toDelete.length / DELETE_CHUNK_SIZE);
  console.log(
    `[cleanup] ghosts to delete: ${toDelete.length} ` +
      `(supabase rows=${statusMap.size}, mssql InStock=${mssqlIds.size}, ` +
      `chunks=${totalChunks}×≤${DELETE_CHUNK_SIZE})`,
  );

  let deleted = 0;
  for (let i = 0; i < toDelete.length; i += DELETE_CHUNK_SIZE) {
    const chunk = toDelete.slice(i, i + DELETE_CHUNK_SIZE);
    const chunkIndex = Math.floor(i / DELETE_CHUNK_SIZE) + 1;

    const { error: deleteError } = await supabase
      .from('products')
      .delete()
      .in('id', chunk);

    if (deleteError) throw deleteError;

    deleted += chunk.length;
    console.log(
      `[cleanup] chunk ${chunkIndex}/${totalChunks}: deleted ${chunk.length} ` +
        `(running total ${deleted}/${toDelete.length})`,
    );
  }

  console.log(`[cleanup] done: deleted=${deleted}`);
  return deleted;
}

async function applyDropSkuUniqueConstraint() {
  console.log('[Schema] products.sku без UNIQUE — upsert по Items.Id (products.id).');
}

async function fetchSyncTaskRequested(supabase) {
  const { data, error } = await supabase
    .from('sync_tasks')
    .select('sync_requested')
    .eq('id', SYNC_TASK_ID)
    .maybeSingle();

  if (error) throw error;
  return Boolean(data?.sync_requested);
}

async function clearSyncTaskRequested(supabase) {
  const { error } = await supabase
    .from('sync_tasks')
    .update({
      sync_requested: false,
      updated_at: new Date().toISOString(),
    })
    .eq('id', SYNC_TASK_ID);

  if (error) throw error;
}

function needsPrimaryPhotoResync(productRow) {
  const imageUrl = String(productRow.image_url || '');
  if (/\.jpe?g/i.test(imageUrl)) return true;
  const images = productRow.images;
  if (Array.isArray(images) && images.length > 0) {
    if (/\.jpe?g/i.test(String(images[0] || ''))) return true;
  }
  return false;
}

function mergePrimaryPhotoIntoImages(primaryUrl, existingImages) {
  const rest = Array.isArray(existingImages)
    ? existingImages
        .map((u) => String(u || '').trim())
        .filter((u) => u.length > 0)
        .slice(1)
    : [];
  return [primaryUrl, ...rest].slice(0, 4);
}

/**
 * Перезаливка фото 0 (Articuls.Image → {sku}.webp) для витрины со старым .jpg.
 * Не требует sync_tasks. Флаг --all-active: все active, не только .jpg.
 */
async function resyncStalePrimaryPhotos(supabase, pool, { allActive = false } = {}) {
  const rows = await fetchAllProducts(
    supabase,
    'id, sku, image_url, images, status, warehouse_attributes',
    'active',
  );
  console.log(`[photo0] active products (full fetch): ${rows.length}`);

  const candidates = rows.filter((p) => {
    if (hasAdminEditedImages(p)) return false;
    return allActive ? true : needsPrimaryPhotoResync(p);
  });
  const skuToProductIds = new Map();
  for (const p of candidates) {
    const sku = String(p.sku || '').trim();
    if (!sku) continue;
    if (!skuToProductIds.has(sku)) skuToProductIds.set(sku, []);
    skuToProductIds.get(sku).push(p);
  }

  const skus = [...skuToProductIds.keys()];
  console.log(
    `[photo0] К обновлению: ${candidates.length} позиций, ${skus.length} уникальных sku` +
      (allActive ? ' (--all-active)' : ' (только legacy .jpg)'),
  );

  let skusUpdated = 0;
  let productsUpdated = 0;
  let skusSkippedNoBlob = 0;
  let skusSkippedUpload = 0;

  for (let i = 0; i < skus.length; i += 1) {
    const sku = skus[i];
    const productRows = skuToProductIds.get(sku) || [];

    let primaryUrl = null;
    try {
      const { slots } = await fetchArticulImageBuffers(pool, sku);
      const imageBuffer = slots[0];
      if (!imageBuffer) {
        skusSkippedNoBlob += 1;
        console.warn(`[photo0 skip] sku=${sku}: Articuls.Image пуст`);
        continue;
      }
      const uploadedPrimary = await uploadArticulImageSlot(
        supabase,
        sku,
        imageBuffer,
        0,
        Date.now(),
      );
      primaryUrl = uploadedPrimary?.url ?? null;
      if (!primaryUrl) {
        skusSkippedUpload += 1;
        console.warn(`[photo0 skip] sku=${sku}: upload slot 0 failed`);
        continue;
      }
    } catch (err) {
      skusSkippedUpload += 1;
      console.warn(
        `[photo0 skip] sku=${sku}:`,
        err instanceof Error ? err.message : err,
      );
      continue;
    }

    skusUpdated += 1;
    for (const row of productRows) {
      const images = mergePrimaryPhotoIntoImages(primaryUrl, row.images);
      const { error: updateError } = await supabase
        .from('products')
        .update({
          image_url: primaryUrl,
          images,
        })
        .eq('id', row.id);
      if (updateError) {
        console.error(`[photo0] update id=${row.id} sku=${sku}:`, updateError.message);
      } else {
        productsUpdated += 1;
      }
    }

    if ((i + 1) % 25 === 0 || i + 1 === skus.length) {
      console.log(
        `[photo0] Прогресс sku: ${i + 1}/${skus.length}, ` +
          `products_updated=${productsUpdated}`,
      );
    }
  }

  console.log('---');
  console.log(
    `[photo0] Готово: skus_updated=${skusUpdated}, products_updated=${productsUpdated}, ` +
      `no_blob=${skusSkippedNoBlob}, upload_fail=${skusSkippedUpload}`,
  );
  return { skusUpdated, productsUpdated, skusSkippedNoBlob, skusSkippedUpload };
}

async function mainResyncPhoto0() {
  requireEnv();
  const allActive = process.argv.includes('--all-active');
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
    realtime: { transport: ws },
  });

  let pool;
  try {
    pool = await runMssqlWithTimeout(
      'sql.connect',
      () => sql.connect(MSSQL_CONFIG),
      null,
      MSSQL_CONNECT_TIMEOUT_MS,
    );
    console.log('MSSQL DrJaw: connected (photo0 resync)');
    await resyncStalePrimaryPhotos(supabase, pool, { allActive });
  } finally {
    if (pool) {
      try {
        await pool.close();
      } catch (closeErr) {
        console.warn('MSSQL pool close:', closeErr);
      }
    }
  }
}

function assertLegacySyncAllowed() {
  const forced =
    process.argv.includes('--force-cutover-override') ||
    process.env.ALLOW_LEGACY_MSSQL_FULL_SYNC === 'true';
  if (!forced) {
    console.error(
      '[sync] BLOCKED: витрина ICN/ANS переведена на Supabase (cutover 2026-11-18). ' +
        'Полный импорт DrJaw→products по умолчанию запрещён — перезапишет продажи и админ-черновики. ' +
        'Точечные операции: scripts/import-items-id-range.js, scripts/archive-mssql-sales.js. ' +
        'Для legacy full sync: node sync.js --force-cutover-override или ALLOW_LEGACY_MSSQL_FULL_SYNC=true',
    );
    process.exit(2);
  }
  console.warn('[sync] WARNING: legacy MSSQL full sync explicitly allowed.');
}

async function main() {
  assertLegacySyncAllowed();
  requireEnv();
  await applyDropSkuUniqueConstraint();
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
    realtime: { transport: ws },
  });

  const syncRequested = await fetchSyncTaskRequested(supabase);
  if (!syncRequested) {
    console.log('No sync requested. Exit.');
    process.exit(0);
  }

  console.log(`[sync_tasks] ${SYNC_TASK_ID}: sync_requested=true — starting import…`);

  let pool;
  let fatalError = null;
  let syncSucceeded = false;

  try {
    pool = await runMssqlWithTimeout(
      'sql.connect',
      () => sql.connect(MSSQL_CONFIG),
      null,
      MSSQL_CONNECT_TIMEOUT_MS,
    );
    console.log('MSSQL DrJaw: connected');

    console.log(
      `Загрузка позиций «В наличии» (DrJaw: ${IN_STOCK_STATUSES.join(' / ')})…`,
    );
    const allInStockRows = await fetchDrJawRows(pool);
    console.log(`MSSQL «В наличии» (Items ⨝ Articuls): ${allInStockRows.length} строк`);

    const rowsToProcess = allInStockRows;
    console.log(`[ПОЛНЫЙ SYNC] К обработке: ${rowsToProcess.length} позиций`);

    const stats = await syncProducts(supabase, pool, allInStockRows, rowsToProcess);

    const deleted = await cleanupRemovedFromMssql(
      supabase,
      stats.mssqlIds,
      stats.statusMap,
      stats.manualReturnLockById,
    );

    const ms = stats.mirrorStats;
    console.log('[sync:mirror] Базы синхронизированы один в один:');
    console.log(`- Всего в локальной базе MSSQL: ${ms?.mssqlTotal ?? stats.mssqlIds.size}`);
    console.log(
      `- Найдено изменений (буквы/фото/цены) для обновления: ${ms?.toUpdate ?? 0}`,
    );
    console.log(`- Новых товаров добавлено: ${ms?.toInsert ?? 0}`);
    console.log(`- Пропущено (уже идеально идентичны): ${ms?.skippedIdentical ?? 0}`);
    console.log(
      `- Перезалито обновленных фото (изменился размер файла): ${ms?.photosReuploadedDueToSize ?? 0}`,
    );
    console.log(`- Полностью удалено (проданные призраки): ${deleted}`);
    console.log('---');
    console.log(
      `Sync done: upserted=${stats.upserted}, skipped_protected=${stats.skippedProtected}, ` +
        `skipped_identical=${stats.mirrorStats?.skippedIdentical ?? 0}, ` +
        `row_errors=${stats.rowErrors ?? 0}, photos=${stats.photosUploaded}, deleted=${deleted}`,
    );
    console.log(
      `Переводы: уникальных в кэше=${stats.cacheSize}, API-вызовов (новых ключей)=${stats.translationApiCalls}`,
    );
    syncSucceeded = true;
  } catch (err) {
    fatalError = err;
    console.error('sync.js import fatal:', err);
  } finally {
    if (pool) {
      try {
        await pool.close();
      } catch (closeErr) {
        console.warn('MSSQL pool close:', closeErr);
      }
    }

    if (syncSucceeded) {
      try {
        await clearSyncTaskRequested(supabase);
        console.log(`[sync_tasks] ${SYNC_TASK_ID}: sync_requested=false (success)`);
      } catch (clearErr) {
        console.error(
          `[sync_tasks] не удалось сбросить sync_requested:`,
          clearErr instanceof Error ? clearErr.message : clearErr,
        );
      }
    } else {
      console.warn(
        `[sync_tasks] ${SYNC_TASK_ID}: import failed — sync_requested остаётся true для повторного cron`,
      );
    }
  }

  if (fatalError) {
    throw fatalError;
  }
}

const isPhoto0Resync = process.argv.includes('--resync-photo0');
const entry = isPhoto0Resync ? mainResyncPhoto0 : main;

module.exports = {
  MSSQL_CONFIG,
  MSSQL_CONNECT_TIMEOUT_MS,
  requireEnv,
  runMssqlWithTimeout,
  buildDesiredScalarsForRow,
  fetchArticulImageBuffers,
  uploadImageUrlsFromSlots,
  upsertProductsInChunks,
  mergeWarehouseImageFingerprints,
  slotMssqlByteSizes,
  resolveStoreLocationFromMart,
  parsePriceKrw,
  applyManufacturerIfEmpty,
};

if (require.main === module) {
  entry().catch((err) => {
    console.error(isPhoto0Resync ? 'photo0 resync fatal:' : 'sync.js fatal:', err);
    process.exit(1);
  });
}
