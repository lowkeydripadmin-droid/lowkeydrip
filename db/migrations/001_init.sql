-- ============================================
-- LOWKEY DRIP — Initial Database Schema
-- Runs automatically on first docker compose up
-- ============================================

-- ── Extensions ────────────────────────────
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";   -- for fast text search

-- ── Products ──────────────────────────────
CREATE TABLE IF NOT EXISTS products (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name            VARCHAR(255) NOT NULL,
    slug            VARCHAR(255) UNIQUE NOT NULL,
    category        VARCHAR(50) NOT NULL CHECK (category IN ('CARGO', 'KOREAN', 'BAGGY', 'WIDE_LEG')),
    description     TEXT,
    price           INTEGER NOT NULL,           -- stored in paise (₹1299 = 129900)
    original_price  INTEGER,                    -- null if no discount
    color           VARCHAR(100),
    fabric          VARCHAR(255),
    badge           VARCHAR(50),
    image_url       VARCHAR(500),
    images          TEXT[],                     -- array of image URLs
    in_stock        BOOLEAN DEFAULT TRUE,
    is_featured     BOOLEAN DEFAULT FALSE,
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Product Variants (sizes) ──────────────
CREATE TABLE IF NOT EXISTS product_variants (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id      UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    size            VARCHAR(10) NOT NULL,       -- XS, S, M, L, XL, 28, 30 etc.
    stock_qty       INTEGER DEFAULT 0,
    sku             VARCHAR(100) UNIQUE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Customers ─────────────────────────────
CREATE TABLE IF NOT EXISTS customers (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email           VARCHAR(255) UNIQUE NOT NULL,
    name            VARCHAR(255),
    phone           VARCHAR(20),
    password_hash   VARCHAR(255),               -- null for social/guest logins
    is_verified     BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Addresses ─────────────────────────────
CREATE TABLE IF NOT EXISTS addresses (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    customer_id     UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    name            VARCHAR(255) NOT NULL,
    phone           VARCHAR(20) NOT NULL,
    line1           VARCHAR(500) NOT NULL,
    line2           VARCHAR(500),
    city            VARCHAR(100) NOT NULL,
    state           VARCHAR(100) NOT NULL,
    pincode         VARCHAR(10) NOT NULL,
    is_default      BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Orders ────────────────────────────────
CREATE TABLE IF NOT EXISTS orders (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_number    VARCHAR(20) UNIQUE NOT NULL,  -- e.g. LKD-2025-00001
    customer_id     UUID REFERENCES customers(id),
    customer_email  VARCHAR(255) NOT NULL,          -- denormalized for guests
    status          VARCHAR(50) DEFAULT 'pending'
                        CHECK (status IN ('pending','confirmed','processing','shipped','delivered','cancelled','refunded')),
    subtotal        INTEGER NOT NULL,               -- in paise
    shipping_fee    INTEGER DEFAULT 0,
    discount        INTEGER DEFAULT 0,
    total           INTEGER NOT NULL,               -- in paise
    payment_method  VARCHAR(50),
    payment_status  VARCHAR(50) DEFAULT 'pending'
                        CHECK (payment_status IN ('pending','paid','failed','refunded')),
    razorpay_order_id   VARCHAR(255),
    razorpay_payment_id VARCHAR(255),
    shipping_address    JSONB,                      -- snapshot at time of order
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Order Items ───────────────────────────
CREATE TABLE IF NOT EXISTS order_items (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id        UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id      UUID NOT NULL REFERENCES products(id),
    variant_id      UUID REFERENCES product_variants(id),
    product_name    VARCHAR(255) NOT NULL,          -- snapshot
    size            VARCHAR(10) NOT NULL,
    quantity        INTEGER NOT NULL DEFAULT 1,
    unit_price      INTEGER NOT NULL,               -- in paise, snapshot
    total_price     INTEGER NOT NULL,               -- in paise
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Email Subscribers ─────────────────────
CREATE TABLE IF NOT EXISTS subscribers (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email           VARCHAR(255) UNIQUE NOT NULL,
    source          VARCHAR(100) DEFAULT 'homepage', -- homepage, drop_alert, etc.
    is_active       BOOLEAN DEFAULT TRUE,
    subscribed_at   TIMESTAMPTZ DEFAULT NOW()
);

-- ── Drop Alerts ───────────────────────────
CREATE TABLE IF NOT EXISTS drop_alerts (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email           VARCHAR(255) NOT NULL,
    product_id      UUID REFERENCES products(id),
    drop_name       VARCHAR(255),                   -- e.g. "Phantom 12-Pocket"
    notified        BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Indexes ───────────────────────────────
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category);
CREATE INDEX IF NOT EXISTS idx_products_active ON products(is_active);
CREATE INDEX IF NOT EXISTS idx_products_slug ON products(slug);
CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_orders_number ON orders(order_number);
CREATE INDEX IF NOT EXISTS idx_variants_product ON product_variants(product_id);

-- ── Updated At Trigger ────────────────────
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER products_updated_at BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER customers_updated_at BEFORE UPDATE ON customers
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER orders_updated_at BEFORE UPDATE ON orders
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── Seed: Sample Products ─────────────────
INSERT INTO products (name, slug, category, description, price, original_price, color, badge, in_stock, is_featured) VALUES
('Tactical 6-Pocket Cargo', 'tactical-6-pocket-cargo', 'CARGO', 'Six deep pockets. Zero excuses. The go-to cargo for those who carry the whole vibe.', 129900, 199900, 'Olive Black', 'NEW', TRUE, TRUE),
('Seoul Straight Trousers', 'seoul-straight-trousers', 'KOREAN', 'Clean silhouette. Tapered ankle. Straight from the streets of Hongdae.', 159900, NULL, 'Ash Grey', 'HOT', TRUE, TRUE),
('Cloud Baggy Denim', 'cloud-baggy-denim', 'BAGGY', 'Oversized. Washed to perfection. Sits low, looks high.', 179900, 249900, 'Acid Wash', 'NEW', TRUE, TRUE),
('Y2K Wide Leg Linen', 'y2k-wide-leg-linen', 'WIDE_LEG', 'Breathable linen. Y2K energy. Wide enough for your whole personality.', 139900, NULL, 'Off White', 'WAVE', TRUE, FALSE),
('8-Pocket Utility Cargo', '8-pocket-utility-cargo', 'CARGO', 'Eight pockets because six just wasn''t enough.', 149900, 219900, 'Caramel Brown', 'NEW', TRUE, FALSE),
('Pleated Tapered Slacks', 'pleated-tapered-slacks', 'KOREAN', 'Front pleats. High waist. The silhouette that broke the internet in Seoul.', 184900, NULL, 'Charcoal', 'K-FIT', TRUE, TRUE)
ON CONFLICT (slug) DO NOTHING;

-- ── Seed: Product Variants ────────────────
INSERT INTO product_variants (product_id, size, stock_qty, sku)
SELECT p.id, v.size, v.qty, p.slug || '-' || v.size
FROM products p
CROSS JOIN (VALUES ('S', 25), ('M', 40), ('L', 35), ('XL', 20)) AS v(size, qty)
ON CONFLICT (sku) DO NOTHING;

-- ============================================
-- Schema ready. LOWKEY DRIP DB is live. 🔥
-- ============================================
