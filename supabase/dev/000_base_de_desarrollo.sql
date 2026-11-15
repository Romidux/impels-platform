-- ================================================================
-- IMPELS COMMERCE — BASE DE DESARROLLO, instalación desde cero
-- ================================================================
-- Archivo GENERADO. No editar a mano: se arma juntando
--   supabase/schema.sql
--   supabase/migrations/*.sql (en orden)
--   src/lib/sql/phase3_announcements.ts y phase5_support.ts
--
-- SOLO para el proyecto de desarrollo. Borra y recrea todo el esquema
-- "public". Si se pega por error en una base con tiendas cargadas, el
-- bloque de abajo corta la ejecución antes de borrar nada.
-- ================================================================

DO $$
BEGIN
  IF to_regclass('public.stores') IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM public.stores LIMIT 1) THEN
      RAISE EXCEPTION 'Esta base ya tiene tiendas cargadas. Este archivo es solo para una base de desarrollo vacía. No se cambió nada.';
    END IF;
  END IF;
END $$;


-- ████████████████████████████████████████████████████████████████
-- schema.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- IMPELS COMMERCE — Complete Database Schema (Canonical)
-- Run this in Supabase SQL Editor for a FRESH install only.
-- ================================================================
--
-- ⚠️  WARNING: This is a DESTRUCTIVE fresh-install script.
--     It drops and recreates the entire public schema.
--     DO NOT run this against an existing database with real data.
--     For incremental changes, use migration files in supabase/migrations/.
--
-- Fresh install: aplicar este schema + todas las migraciones
-- numeradas en supabase/migrations/ (en orden numérico ascendente).
--

-- 🚨 RESETEO LIMPIO: Borra todo para evitar errores de "already exists"
DROP SCHEMA public CASCADE;
CREATE SCHEMA public;
GRANT ALL ON SCHEMA public TO postgres;
GRANT ALL ON SCHEMA public TO public;

-- Restore Supabase role permissions (lost after DROP SCHEMA)
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL ROUTINES IN SCHEMA public TO anon, authenticated, service_role;

-- Make sure future tables/sequences/functions also get the right permissions
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON ROUTINES TO anon, authenticated, service_role;

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ================================================================
-- 1. FUNCTIONS (must exist before triggers reference them)
-- ================================================================

-- Auto-update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Auto-calculate product stock status
CREATE OR REPLACE FUNCTION update_product_stock_status()
RETURNS TRIGGER AS $$
DECLARE
  v_has_stock BOOLEAN;
BEGIN
  IF NOT NEW.track_inventory THEN
    NEW.stock_status := 'available';
    RETURN NEW;
  END IF;

  IF NEW.allow_backorder THEN
    NEW.stock_status := 'available';
    RETURN NEW;
  END IF;

  IF NEW.manage_stock_by_variant THEN
    SELECT EXISTS (
      SELECT 1
      FROM product_variant_combinations
      WHERE product_id = NEW.id
        AND stock > 0
        AND is_active = TRUE
    ) INTO v_has_stock;

    IF v_has_stock THEN
      NEW.stock_status := 'available';
    ELSE
      NEW.stock_status := 'out_of_stock';
    END IF;
  ELSE
    IF NEW.stock_quantity > 0 THEN
      NEW.stock_status := 'available';
    ELSE
      NEW.stock_status := 'out_of_stock';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger: when variant stock changes, touch the parent product
CREATE OR REPLACE FUNCTION trigger_variant_update_product()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE products
  SET updated_at = NOW()
  WHERE id = NEW.product_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ================================================================
-- 2. TABLES (in FK dependency order)
-- ================================================================

-- ── STORES ──────────────────────────────────────────────────────
CREATE TABLE public.stores (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  name text NOT NULL,
  slug text NOT NULL,
  description text NULL,
  logo_url text NULL,
  owner_id uuid NOT NULL,
  plan text NOT NULL DEFAULT 'free'::text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT stores_pkey PRIMARY KEY (id),
  CONSTRAINT stores_slug_key UNIQUE (slug),
  CONSTRAINT stores_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users (id) ON DELETE CASCADE,
  CONSTRAINT stores_plan_check CHECK (plan = ANY (ARRAY['free','pro']))
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_stores_slug ON public.stores USING btree (slug);
CREATE INDEX IF NOT EXISTS idx_stores_owner ON public.stores USING btree (owner_id);

CREATE TRIGGER trg_stores_updated_at
  BEFORE UPDATE ON stores
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ── STORE MEMBERS ───────────────────────────────────────────────
CREATE TABLE public.store_members (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  user_id uuid NOT NULL,
  role text NOT NULL DEFAULT 'editor'::text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT store_members_pkey PRIMARY KEY (id),
  CONSTRAINT store_members_store_id_user_id_key UNIQUE (store_id, user_id),
  CONSTRAINT store_members_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE,
  CONSTRAINT store_members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE,
  CONSTRAINT store_members_role_check CHECK (role = ANY (ARRAY['owner','admin','editor']))
) TABLESPACE pg_default;

-- ── STORE SETTINGS ──────────────────────────────────────────────
CREATE TABLE public.store_settings (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  currency text NOT NULL DEFAULT 'Gs'::text,
  whatsapp_number text NULL,
  contact_email text NULL,
  instagram_url text NULL,
  facebook_url text NULL,
  tiktok_url text NULL,
  twitter_url text NULL,
  template text NOT NULL DEFAULT 'modern'::text,
  primary_color text NOT NULL DEFAULT '#2563eb'::text,
  secondary_color text NOT NULL DEFAULT '#7c3aed'::text,
  hero_title text NULL,
  hero_subtitle text NULL,
  benefits_bar_items jsonb NULL DEFAULT '[]'::jsonb,
  google_analytics_id text NULL,
  meta_pixel_id text NULL,
  product_image_ratio text NOT NULL DEFAULT '4:5',
  CONSTRAINT store_settings_pkey PRIMARY KEY (id),
  CONSTRAINT store_settings_store_id_key UNIQUE (store_id),
  CONSTRAINT store_settings_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE,
  CONSTRAINT store_settings_template_check CHECK (template = ANY (ARRAY['minimal','modern','brand']))
) TABLESPACE pg_default;

-- ── STORE BRANDING ──────────────────────────────────────────────
CREATE TABLE public.store_branding (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  logo_url text NULL,
  favicon_url text NULL,
  hero_banner_url text NULL,
  promo_banner_url text NULL,
  promo_banner_title text NULL,
  promo_banner_subtitle text NULL,
  promo_banner_cta text NULL,
  promo_banner_url_link text NULL,
  footer_categories_label text NULL DEFAULT 'Productos'::text,
  footer_contact_label text NULL DEFAULT 'Contacto'::text,
  CONSTRAINT store_branding_pkey PRIMARY KEY (id),
  CONSTRAINT store_branding_store_id_key UNIQUE (store_id),
  CONSTRAINT store_branding_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- ── STORE SECTIONS VISIBILITY ───────────────────────────────────
CREATE TABLE public.store_sections_visibility (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  section text NOT NULL,
  is_visible boolean NOT NULL DEFAULT true,
  sort_order integer NOT NULL DEFAULT 0,
  CONSTRAINT store_sections_visibility_pkey PRIMARY KEY (id),
  CONSTRAINT store_sections_visibility_store_id_section_key UNIQUE (store_id, section),
  CONSTRAINT store_sections_visibility_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- ── STORE NAVIGATION ────────────────────────────────────────────
CREATE TABLE public.store_navigation (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  label text NOT NULL,
  url text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  CONSTRAINT store_navigation_pkey PRIMARY KEY (id),
  CONSTRAINT store_navigation_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_store_navigation_store ON public.store_navigation USING btree (store_id);

-- ── CATEGORIES ──────────────────────────────────────────────────
CREATE TABLE public.categories (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  parent_id uuid NULL,
  name text NOT NULL,
  slug text NOT NULL,
  image_url text NULL,
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT categories_pkey PRIMARY KEY (id),
  CONSTRAINT categories_store_id_slug_key UNIQUE (store_id, slug),
  CONSTRAINT categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES categories (id) ON DELETE SET NULL,
  CONSTRAINT categories_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_categories_store ON public.categories USING btree (store_id);
CREATE INDEX IF NOT EXISTS idx_categories_parent ON public.categories USING btree (parent_id);

-- ── PRODUCTS ────────────────────────────────────────────────────
CREATE TABLE public.products (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  category_id uuid NULL,
  name text NOT NULL,
  slug text NOT NULL,
  description text NULL,
  price numeric(12, 2) NOT NULL DEFAULT 0,
  compare_at_price numeric(12, 2) NULL,
  show_price boolean NOT NULL DEFAULT true,
  visibility text NOT NULL DEFAULT 'visible'::text,
  stock_status text NOT NULL DEFAULT 'available'::text,
  is_featured boolean NOT NULL DEFAULT false,
  tags text[] NOT NULL DEFAULT '{}'::text[],
  has_variants boolean NOT NULL DEFAULT false,
  stock_quantity integer NOT NULL DEFAULT 0,
  track_inventory boolean NOT NULL DEFAULT false,
  allow_backorder boolean NOT NULL DEFAULT false,
  manage_stock_by_variant boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT products_pkey PRIMARY KEY (id),
  CONSTRAINT products_store_id_slug_key UNIQUE (store_id, slug),
  CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL,
  CONSTRAINT products_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE,
  CONSTRAINT products_stock_status_check CHECK (stock_status = ANY (ARRAY['available','out_of_stock'])),
  CONSTRAINT products_visibility_check CHECK (visibility = ANY (ARRAY['visible','hidden']))
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_store ON public.products USING btree (store_id);
CREATE INDEX IF NOT EXISTS idx_products_category ON public.products USING btree (category_id);
CREATE INDEX IF NOT EXISTS idx_products_visibility ON public.products USING btree (visibility);
CREATE INDEX IF NOT EXISTS idx_products_featured ON public.products USING btree (is_featured);

CREATE TRIGGER trg_products_stock_status
  BEFORE INSERT OR UPDATE OF stock_quantity, track_inventory, allow_backorder, manage_stock_by_variant
  ON products
  FOR EACH ROW EXECUTE FUNCTION update_product_stock_status();

CREATE TRIGGER trg_products_updated_at
  BEFORE UPDATE ON products
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ── PRODUCT IMAGES ──────────────────────────────────────────────
CREATE TABLE public.product_images (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  product_id uuid NOT NULL,
  url text NOT NULL,
  alt text NULL,
  sort_order integer NOT NULL DEFAULT 0,
  is_primary boolean NOT NULL DEFAULT false,
  CONSTRAINT product_images_pkey PRIMARY KEY (id),
  CONSTRAINT product_images_product_id_fkey FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_product_images_product ON public.product_images USING btree (product_id);

-- ── PRODUCT OPTION TYPES ────────────────────────────────────────
CREATE TABLE public.product_option_types (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  product_id uuid NOT NULL,
  store_id uuid NOT NULL,
  name text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  CONSTRAINT product_option_types_pkey PRIMARY KEY (id),
  CONSTRAINT product_option_types_product_id_fkey FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE,
  CONSTRAINT product_option_types_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- ── PRODUCT OPTION VALUES ───────────────────────────────────────
CREATE TABLE public.product_option_values (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  option_type_id uuid NOT NULL,
  value text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  CONSTRAINT product_option_values_pkey PRIMARY KEY (id),
  CONSTRAINT product_option_values_option_type_id_fkey FOREIGN KEY (option_type_id) REFERENCES product_option_types (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- ── PRODUCT VARIANT COMBINATIONS ────────────────────────────────
CREATE TABLE public.product_variant_combinations (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  product_id uuid NOT NULL,
  option_values uuid[] NOT NULL DEFAULT '{}'::uuid[],
  price numeric(12, 2) NULL,
  stock integer NOT NULL DEFAULT 0,
  sku text NULL,
  is_active boolean NOT NULL DEFAULT true,
  CONSTRAINT product_variant_combinations_pkey PRIMARY KEY (id),
  CONSTRAINT product_variant_combinations_product_id_fkey FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
) TABLESPACE pg_default;

CREATE TRIGGER trg_variant_stock_change
  AFTER UPDATE OF stock, is_active ON product_variant_combinations
  FOR EACH ROW EXECUTE FUNCTION trigger_variant_update_product();

-- ── CUSTOMERS ───────────────────────────────────────────────────
CREATE TABLE public.customers (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  name text NOT NULL,
  email text NULL,
  phone text NULL,
  notes text NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT customers_pkey PRIMARY KEY (id),
  CONSTRAINT customers_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_customers_store ON public.customers USING btree (store_id);

-- ── ORDERS ──────────────────────────────────────────────────────
CREATE TABLE public.orders (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  store_id uuid NOT NULL,
  customer_name text NOT NULL,
  customer_phone text NOT NULL,
  customer_email text NULL,
  customer_address text NULL,
  customer_notes text NULL,
  items jsonb NOT NULL DEFAULT '[]'::jsonb,
  subtotal numeric(12, 2) NOT NULL DEFAULT 0,
  total numeric(12, 2) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'new'::text,
  customer_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT orders_pkey PRIMARY KEY (id),
  CONSTRAINT orders_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE SET NULL,
  CONSTRAINT orders_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores (id) ON DELETE CASCADE,
  CONSTRAINT orders_status_check CHECK (status = ANY (ARRAY['new','confirmed','processing','delivered','cancelled']))
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_orders_store ON public.orders USING btree (store_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON public.orders USING btree (status);
CREATE INDEX IF NOT EXISTS idx_orders_created ON public.orders USING btree (created_at DESC);

CREATE TRIGGER trg_orders_updated_at
  BEFORE UPDATE ON orders
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ================================================================
-- 3. ROW LEVEL SECURITY
-- ================================================================

ALTER TABLE stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE store_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE store_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE store_branding ENABLE ROW LEVEL SECURITY;
ALTER TABLE store_sections_visibility ENABLE ROW LEVEL SECURITY;
ALTER TABLE store_navigation ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_option_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_option_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_variant_combinations ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;

-- ================================================================
-- 4. SECURITY DEFINER HELPER FUNCTIONS
-- ================================================================

CREATE OR REPLACE FUNCTION public.is_store_owner(_store_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.stores
    WHERE id = _store_id AND owner_id = _user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.is_store_member(_store_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.store_members
    WHERE store_id = _store_id AND user_id = _user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.has_store_access(_store_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.stores WHERE id = _store_id AND owner_id = _user_id
  )
  OR EXISTS (
    SELECT 1 FROM public.store_members WHERE store_id = _store_id AND user_id = _user_id
  );
$$;

-- ================================================================
-- 5. RLS POLICIES
-- ================================================================

-- ── STORES ──────────────────────────────────────────────────────
CREATE POLICY "Public can view active stores"
  ON stores FOR SELECT
  USING (is_active = TRUE);

CREATE POLICY "Owners can insert stores"
  ON stores FOR INSERT
  WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can update stores"
  ON stores FOR UPDATE
  USING (auth.uid() = owner_id)
  WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can delete stores"
  ON stores FOR DELETE
  USING (auth.uid() = owner_id);

CREATE POLICY "Members can view their stores"
  ON stores FOR SELECT
  USING (
    auth.uid() = owner_id OR
    public.is_store_member(id, auth.uid())
  );

-- ── STORE MEMBERS ───────────────────────────────────────────────
CREATE POLICY "Owners can manage team"
  ON store_members FOR ALL
  USING (public.is_store_owner(store_id, auth.uid()))
  WITH CHECK (public.is_store_owner(store_id, auth.uid()));

CREATE POLICY "Members can view team"
  ON store_members FOR SELECT
  USING (
    user_id = auth.uid() OR
    public.is_store_owner(store_id, auth.uid())
  );

-- ── STORE SETTINGS ──────────────────────────────────────────────
CREATE POLICY "Public can view store settings"
  ON store_settings FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = store_settings.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Owner and admin manage settings"
  ON store_settings FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── STORE BRANDING ──────────────────────────────────────────────
CREATE POLICY "Public can view branding"
  ON store_branding FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = store_branding.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Owner admin manage branding"
  ON store_branding FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── STORE SECTIONS VISIBILITY ───────────────────────────────────
CREATE POLICY "Public can view sections"
  ON store_sections_visibility FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = store_sections_visibility.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Owner admin manage sections"
  ON store_sections_visibility FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── STORE NAVIGATION ────────────────────────────────────────────
CREATE POLICY "Public can view navigation"
  ON store_navigation FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = store_navigation.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Owner admin manage navigation"
  ON store_navigation FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── CATEGORIES (hardened — requires active store) ───────────────
CREATE POLICY "Public can view categories"
  ON categories FOR SELECT
  USING (
    is_active = TRUE
    AND EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = categories.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Store members can manage categories"
  ON categories FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── PRODUCTS (hardened — requires active store) ─────────────────
CREATE POLICY "Public can view visible products"
  ON products FOR SELECT
  USING (
    visibility = 'visible'
    AND EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = products.store_id AND s.is_active = TRUE
    )
  );

CREATE POLICY "Store members can manage products"
  ON products FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── PRODUCT IMAGES ──────────────────────────────────────────────
CREATE POLICY "Public can view product images"
  ON product_images FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.products p
      JOIN public.stores s ON s.id = p.store_id
      WHERE p.id = product_images.product_id
        AND p.visibility = 'visible'
        AND s.is_active = TRUE
    )
  );

CREATE POLICY "Store members manage images"
  ON product_images FOR ALL
  USING (
    EXISTS (SELECT 1 FROM products p WHERE p.id = product_images.product_id AND public.has_store_access(p.store_id, auth.uid()))
  )
  WITH CHECK (
    EXISTS (SELECT 1 FROM products p WHERE p.id = product_images.product_id AND public.has_store_access(p.store_id, auth.uid()))
  );

-- ── PRODUCT OPTION TYPES ────────────────────────────────────────
CREATE POLICY "Public can view option types"
  ON product_option_types FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.products p
      JOIN public.stores s ON s.id = p.store_id
      WHERE p.id = product_option_types.product_id
        AND p.visibility = 'visible'
        AND s.is_active = TRUE
    )
  );

CREATE POLICY "Store members manage option types"
  ON product_option_types FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── PRODUCT OPTION VALUES ───────────────────────────────────────
CREATE POLICY "Public can view option values"
  ON product_option_values FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.product_option_types pot
      JOIN public.products p ON p.id = pot.product_id
      JOIN public.stores s ON s.id = p.store_id
      WHERE pot.id = product_option_values.option_type_id
        AND p.visibility = 'visible'
        AND s.is_active = TRUE
    )
  );

CREATE POLICY "Members manage option values"
  ON product_option_values FOR ALL
  USING (
    EXISTS (SELECT 1 FROM product_option_types ot WHERE ot.id = product_option_values.option_type_id AND public.has_store_access(ot.store_id, auth.uid()))
  )
  WITH CHECK (
    EXISTS (SELECT 1 FROM product_option_types ot WHERE ot.id = product_option_values.option_type_id AND public.has_store_access(ot.store_id, auth.uid()))
  );

-- ── PRODUCT VARIANT COMBINATIONS ────────────────────────────────
CREATE POLICY "Public can view variants"
  ON product_variant_combinations FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.products p
      JOIN public.stores s ON s.id = p.store_id
      WHERE p.id = product_variant_combinations.product_id
        AND p.visibility = 'visible'
        AND s.is_active = TRUE
    )
  );

CREATE POLICY "Members manage variants"
  ON product_variant_combinations FOR ALL
  USING (
    EXISTS (SELECT 1 FROM products p WHERE p.id = product_variant_combinations.product_id AND public.has_store_access(p.store_id, auth.uid()))
  )
  WITH CHECK (
    EXISTS (SELECT 1 FROM products p WHERE p.id = product_variant_combinations.product_id AND public.has_store_access(p.store_id, auth.uid()))
  );

-- ── CUSTOMERS ───────────────────────────────────────────────────
CREATE POLICY "Store members can manage customers"
  ON customers FOR ALL
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ── ORDERS ──────────────────────────────────────────────────────
-- Public inserts go through the RPC; direct inserts only for service_role
CREATE POLICY "Service role can create orders directly"
  ON orders FOR INSERT
  WITH CHECK (auth.role() = 'service_role');

CREATE POLICY "Store members can view orders"
  ON orders FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

CREATE POLICY "Store members can update orders"
  ON orders FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

-- ================================================================
-- 6. STORAGE BUCKETS (hardened — multi-tenant isolation)
-- ================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES ('product-images', 'product-images', TRUE)
ON CONFLICT (id) DO NOTHING;

-- Public read: anyone can view images (bucket is public)
DROP POLICY IF EXISTS "Public can view product images" ON storage.objects;
CREATE POLICY "Public can view product images"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'product-images');

-- Upload: authenticated user must have access to the store matching the path prefix
--
-- ⚠️  MANDATORY PATH CONVENTION:
--     All uploads MUST use path: {store_id}/{filename}
--     Example: "a1b2c3d4-e5f6-.../1712345678-0.jpg"
--     The first folder segment is extracted and validated as UUID.
--     If the path is flat (no folder) or the prefix is not a valid UUID,
--     the policy will DENY the operation silently.
--
-- This is enforced in ProductForm.tsx line 272:
--     const path = `${storeId}/${Date.now()}-${index}.${ext}`;
DROP POLICY IF EXISTS "Authenticated users can upload product images" ON storage.objects;
DROP POLICY IF EXISTS "Store owners can upload product images" ON storage.objects;
CREATE POLICY "Store owners can upload product images"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'product-images'
    AND auth.role() = 'authenticated'
    -- Guard: path must have at least one folder segment
    AND array_length(storage.foldername(name), 1) >= 1
    -- Guard: first segment must be a valid UUID (store_id)
    AND (storage.foldername(name))[1]::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    -- Ownership: user must have access to that store
    AND public.has_store_access(
      (storage.foldername(name))[1]::uuid,
      auth.uid()
    )
  );

-- Delete: authenticated user must have access to the store matching the path prefix
-- Same defensive guards as upload above.
DROP POLICY IF EXISTS "Users can delete own product images" ON storage.objects;
DROP POLICY IF EXISTS "Store owners can delete own images" ON storage.objects;
CREATE POLICY "Store owners can delete own images"
  ON storage.objects FOR DELETE
  USING (
    bucket_id = 'product-images'
    AND auth.uid() IS NOT NULL
    -- Guard: path must have at least one folder segment
    AND array_length(storage.foldername(name), 1) >= 1
    -- Guard: first segment must be a valid UUID
    AND (storage.foldername(name))[1]::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    -- Ownership: user must have access to that store
    AND public.has_store_access(
      (storage.foldername(name))[1]::uuid,
      auth.uid()
    )
  );

-- ================================================================
-- 7. RPC: ATOMIC CHECKOUT WITH STOCK DEDUCTION
-- ================================================================

CREATE OR REPLACE FUNCTION public.create_order_and_deduct_stock(
  p_store_id UUID,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_customer_email TEXT,
  p_customer_address TEXT,
  p_customer_notes TEXT,
  p_items JSONB,
  p_subtotal NUMERIC,
  p_total NUMERIC
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id UUID;
  v_item JSONB;

  v_product_id UUID;
  v_variant_id UUID;
  v_variant_id_str TEXT;
  v_quantity INT;

  v_product_store_id UUID;
  v_has_variants BOOLEAN;
  v_track_inventory BOOLEAN;
  v_allow_backorder BOOLEAN;
  v_stock_quantity INT;

  v_variant_product_id UUID;
  v_variant_stock INT;
BEGIN
  -- Validate active store
  IF NOT EXISTS (
    SELECT 1 FROM public.stores s
    WHERE s.id = p_store_id AND s.is_active = TRUE
  ) THEN
    RAISE EXCEPTION 'La tienda no existe o no está activa';
  END IF;

  -- Validate items
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El pedido no tiene items válidos';
  END IF;

  -- Create order in processing status (will be set to 'new' at end)
  INSERT INTO public.orders (
    store_id, customer_name, customer_phone, customer_email,
    customer_address, customer_notes, items, subtotal, total, status
  )
  VALUES (
    p_store_id, p_customer_name, p_customer_phone, p_customer_email,
    p_customer_address, p_customer_notes, p_items, p_subtotal, p_total, 'processing'
  )
  RETURNING id INTO v_order_id;

  -- Process each item
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_product_id := (v_item->>'product_id')::UUID;
    v_quantity := (v_item->>'quantity')::INT;
    v_variant_id_str := v_item->>'variant_combination_id';
    v_variant_id := NULL;

    IF COALESCE(v_variant_id_str, '') NOT IN ('', 'null') THEN
      v_variant_id := v_variant_id_str::UUID;
    END IF;

    IF v_product_id IS NULL OR v_quantity IS NULL OR v_quantity <= 0 THEN
      RAISE EXCEPTION 'Item inválido en el pedido';
    END IF;

    -- Lock product row and validate it belongs to this store
    SELECT p.store_id, p.has_variants, p.track_inventory, p.allow_backorder, p.stock_quantity
    INTO v_product_store_id, v_has_variants, v_track_inventory, v_allow_backorder, v_stock_quantity
    FROM public.products p
    WHERE p.id = v_product_id AND p.store_id = p_store_id AND p.visibility = 'visible'
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Producto no encontrado para esta tienda';
    END IF;

    -- Variant validation
    IF v_has_variants THEN
      IF v_variant_id IS NULL THEN
        RAISE EXCEPTION 'Debe elegir una variante para este producto';
      END IF;

      SELECT pvc.product_id, pvc.stock
      INTO v_variant_product_id, v_variant_stock
      FROM public.product_variant_combinations pvc
      WHERE pvc.id = v_variant_id AND pvc.product_id = v_product_id AND pvc.is_active = TRUE
      FOR UPDATE;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'Variante inválida para este producto';
      END IF;
    ELSE
      IF v_variant_id IS NOT NULL THEN
        RAISE EXCEPTION 'Este producto no usa variantes';
      END IF;
    END IF;

    -- Stock deduction
    IF v_track_inventory THEN
      IF v_has_variants THEN
        IF v_variant_stock < v_quantity AND v_allow_backorder = FALSE THEN
          RAISE EXCEPTION 'Stock insuficiente para la variante';
        END IF;
        UPDATE public.product_variant_combinations SET stock = stock - v_quantity WHERE id = v_variant_id;
      ELSE
        IF v_stock_quantity < v_quantity AND v_allow_backorder = FALSE THEN
          RAISE EXCEPTION 'Stock insuficiente para el producto';
        END IF;
        UPDATE public.products SET stock_quantity = stock_quantity - v_quantity WHERE id = v_product_id AND store_id = p_store_id;
      END IF;
    END IF;
  END LOOP;

  -- Finalize: set status to 'new'
  UPDATE public.orders SET status = 'new' WHERE id = v_order_id;

  RETURN v_order_id;
END;
$$;


-- ████████████████████████████████████████████████████████████████
-- migrations/005_customers.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 005: CUSTOMERS (SAFE VERSION - FINAL)
-- ================================================================

-- 1. Renombramientos Seguros (Evita error si la columna no existe)
DO $$
BEGIN
  IF EXISTS(SELECT * FROM information_schema.columns WHERE table_name='customers' AND column_name='name') THEN
    ALTER TABLE public.customers RENAME COLUMN name TO full_name;
  END IF;
  IF EXISTS(SELECT * FROM information_schema.columns WHERE table_name='customers' AND column_name='phone') THEN
    ALTER TABLE public.customers RENAME COLUMN phone TO phone_number;
  END IF;
END $$;

-- 2. Añadir Columnas (Idempotente)
ALTER TABLE public.customers 
  ADD COLUMN IF NOT EXISTS doc_type text,
  ADD COLUMN IF NOT EXISTS doc_number text,
  ADD COLUMN IF NOT EXISTS doc_verifier text,
  ADD COLUMN IF NOT EXISTS phone_country_code text DEFAULT '+595',
  ADD COLUMN IF NOT EXISTS address text,
  ADD COLUMN IF NOT EXISTS neighborhood text,
  ADD COLUMN IF NOT EXISTS city text,
  ADD COLUMN IF NOT EXISTS notes text,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

-- 3. Constraint de Órdenes a Clientes
DO $$
BEGIN
    ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS customer_id UUID;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'orders_customer_id_fkey'
    ) THEN
        ALTER TABLE public.orders 
        ADD CONSTRAINT orders_customer_id_fkey 
        FOREIGN KEY (customer_id) REFERENCES public.customers (id) ON DELETE SET NULL;
    END IF;
END $$;

-- 4. Creación Segura del Helper function para updated_at
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 5. Índices para Performance y Búsqueda
CREATE INDEX IF NOT EXISTS idx_customers_store_id ON public.customers(store_id);
-- Indice Funcional para escaneo normalizado:
CREATE INDEX IF NOT EXISTS idx_customers_store_phone_normalized ON public.customers (store_id, regexp_replace(phone_number, '\D', '', 'g'));
CREATE INDEX IF NOT EXISTS idx_customers_store_email_normalized ON public.customers(store_id, lower(trim(email)));
CREATE INDEX IF NOT EXISTS idx_orders_customer_id ON public.orders(customer_id);

-- 6. Trigger Updated At
DROP TRIGGER IF EXISTS trg_customers_updated_at ON public.customers;
CREATE TRIGGER trg_customers_updated_at
  BEFORE UPDATE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ================================================================
-- ROW LEVEL SECURITY (RLS)
-- ================================================================

ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Store members can view customers" ON public.customers;
CREATE POLICY "Store members can view customers"
  ON public.customers FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Store owners/admins can insert customers" ON public.customers;
CREATE POLICY "Store owners/admins can insert customers"
  ON public.customers FOR INSERT
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Store owners/admins can update customers" ON public.customers;
CREATE POLICY "Store owners/admins can update customers"
  ON public.customers FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Store owners/admins can delete customers" ON public.customers;
CREATE POLICY "Store owners/admins can delete customers"
  ON public.customers FOR DELETE
  USING (public.has_store_access(store_id, auth.uid()));

-- ================================================================
-- CHECKOUT RPC (REFORZADA Y BLINDADA)
-- ================================================================
CREATE OR REPLACE FUNCTION public.create_order_and_deduct_stock(
  p_store_id UUID,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_phone_country_code TEXT DEFAULT '+595',
  p_customer_email TEXT DEFAULT NULL,
  p_customer_city TEXT DEFAULT NULL,
  p_customer_neighborhood TEXT DEFAULT NULL,
  p_customer_address TEXT DEFAULT NULL,
  p_customer_notes TEXT DEFAULT NULL,
  p_items JSONB DEFAULT '[]',
  p_subtotal NUMERIC DEFAULT 0,
  p_total NUMERIC DEFAULT 0
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER   -- IMPORTANTE: Bypassa internamente RLS pero lo reforzamos aquí
SET search_path = public
AS $$
DECLARE
  v_order_id UUID;
  v_customer_id UUID;
  v_item RECORD;

  v_product_id UUID;
  v_variant_id UUID;
  v_variant_id_str TEXT;
  v_quantity INT;

  v_product_store_id UUID;
  v_has_variants BOOLEAN;
  v_track_inventory BOOLEAN;
  v_allow_backorder BOOLEAN;
  v_stock_quantity INT;

  v_variant_product_id UUID;
  v_variant_stock INT;
  
  v_clean_phone TEXT;
BEGIN
  -- VALIDACIÓN 0: Obligatoriedad de datos vitales
  IF p_customer_phone IS NULL OR trim(p_customer_phone) = '' THEN
    RAISE EXCEPTION 'El teléfono del cliente es obligatorio';
  END IF;

  IF p_customer_name IS NULL OR trim(p_customer_name) = '' THEN
    RAISE EXCEPTION 'El nombre del cliente es obligatorio';
  END IF;

  -- VALIDACIÓN 1: Verificar que la tienda existe y está activa
  IF NOT EXISTS (
    SELECT 1 FROM public.stores s
    WHERE s.id = p_store_id AND s.is_active = TRUE
  ) THEN
    RAISE EXCEPTION 'La tienda no existe o no está activa';
  END IF;

  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El pedido no tiene items válidos';
  END IF;
  
  -- Normalizamos teléfono entrante
  v_clean_phone := regexp_replace(p_customer_phone, '\D', '', 'g');

  -- BUSCAR CLIENTE EXISTENTE (Normalizado)
  SELECT id INTO v_customer_id 
  FROM public.customers 
  WHERE store_id = p_store_id 
    AND regexp_replace(phone_number, '\D', '', 'g') = v_clean_phone
  LIMIT 1;

  -- Búsqueda por e-mail normalizado si no hay match de celular
  IF v_customer_id IS NULL AND p_customer_email IS NOT NULL AND trim(p_customer_email) != '' THEN
    SELECT id INTO v_customer_id 
    FROM public.customers 
    WHERE store_id = p_store_id AND lower(trim(email)) = lower(trim(p_customer_email))
    LIMIT 1;
  END IF;

  IF v_customer_id IS NULL THEN
    -- Crear cliente nuevo
    INSERT INTO public.customers (
      store_id, 
      full_name, 
      phone_country_code, 
      phone_number, 
      email, 
      city, 
      neighborhood, 
      address, 
      notes
    ) VALUES (
      p_store_id, 
      TRIM(p_customer_name), 
      TRIM(p_phone_country_code), 
      TRIM(p_customer_phone), 
      lower(trim(p_customer_email)), 
      TRIM(p_customer_city), 
      TRIM(p_customer_neighborhood), 
      TRIM(p_customer_address), 
      p_customer_notes
    ) RETURNING id INTO v_customer_id;
  ELSE
    -- UPDATE SUAVE DE CLIENTE EXISTENTE (Robustecido nulos)
    UPDATE public.customers
    SET 
      full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(p_customer_name), '')),
      email = COALESCE(NULLIF(TRIM(email), ''), NULLIF(lower(trim(p_customer_email)), '')),
      phone_country_code = COALESCE(NULLIF(TRIM(phone_country_code), ''), NULLIF(TRIM(p_phone_country_code), '')),
      city = COALESCE(NULLIF(TRIM(city), ''), NULLIF(TRIM(p_customer_city), '')),
      neighborhood = COALESCE(NULLIF(TRIM(neighborhood), ''), NULLIF(TRIM(p_customer_neighborhood), '')),
      address = COALESCE(NULLIF(TRIM(address), ''), NULLIF(TRIM(p_customer_address), ''))
    WHERE id = v_customer_id;
  END IF;

  -- Crear Orden con el customer_id enlazado y datos legacy para compat
  INSERT INTO public.orders (
    store_id,
    customer_id,
    customer_name,
    customer_phone,
    customer_email,
    customer_address,
    customer_notes,
    items,
    subtotal,
    total,
    status
  )
  VALUES (
    p_store_id,
    v_customer_id,
    TRIM(p_customer_name),
    TRIM(p_customer_phone),
    lower(trim(p_customer_email)),
    TRIM(p_customer_address),
    p_customer_notes,
    p_items,
    p_subtotal,
    p_total,
    'processing'
  )
  RETURNING id INTO v_order_id;

  -- Procesamiento de Items y Descuento de Stock
  FOR v_item IN
    SELECT * FROM jsonb_to_recordset(p_items) AS x(
      product_id UUID, 
      quantity INTEGER, 
      variant_combination_id UUID
    )
  LOOP
    v_product_id := v_item.product_id;
    v_quantity := v_item.quantity;
    v_variant_id := v_item.variant_combination_id;

    IF v_product_id IS NULL OR v_quantity IS NULL OR v_quantity <= 0 THEN
      RAISE EXCEPTION 'Item inválido en el pedido';
    END IF;

    -- VALIDACIÓN 2: Que el producto pertenezca a ESTA tienda
    SELECT
      p.store_id,
      p.has_variants,
      p.track_inventory,
      p.allow_backorder,
      p.stock_quantity
    INTO
      v_product_store_id,
      v_has_variants,
      v_track_inventory,
      v_allow_backorder,
      v_stock_quantity
    FROM public.products p
    WHERE p.id = v_product_id
      AND p.store_id = p_store_id   -- ESCLUSA DE SEGURIDAD
      AND p.visibility = 'visible'
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Producto no encontrado para esta tienda';
    END IF;

    IF v_has_variants THEN
      IF v_variant_id IS NULL THEN
        RAISE EXCEPTION 'Debe elegir una variante para este producto';
      END IF;

      -- VALIDACIÓN 3: Que la variante le pertenezca a ESTE producto en ESTA tienda
      SELECT
        pvc.product_id,
        pvc.stock
      INTO
        v_variant_product_id,
        v_variant_stock
      FROM public.product_variant_combinations pvc
      WHERE pvc.id = v_variant_id
        AND pvc.product_id = v_product_id  -- ESCLUSA DE SEGURIDAD 2
        AND pvc.is_active = TRUE
      FOR UPDATE;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'Variante inválida para este producto';
      END IF;
    ELSE
      IF v_variant_id IS NOT NULL THEN
        RAISE EXCEPTION 'Este producto no usa variantes';
      END IF;
    END IF;

    -- Lógica de descuento real
    IF v_track_inventory THEN
      IF v_has_variants THEN
        IF v_variant_stock < v_quantity AND v_allow_backorder = FALSE THEN
          RAISE EXCEPTION 'Stock insuficiente para la variante';
        END IF;

        UPDATE public.product_variant_combinations
        SET stock = stock - v_quantity
        WHERE id = v_variant_id;
      ELSE
        IF v_stock_quantity < v_quantity AND v_allow_backorder = FALSE THEN
          RAISE EXCEPTION 'Stock insuficiente para el producto';
        END IF;

        UPDATE public.products
        SET stock_quantity = stock_quantity - v_quantity
        WHERE id = v_product_id
          AND store_id = p_store_id;
      END IF;
    END IF;
  END LOOP;

  -- Mover a nueva orden tras validar stocks
  UPDATE public.orders
  SET status = 'new'
  WHERE id = v_order_id;

  RETURN v_order_id;
END;
$$;


-- ████████████████████████████████████████████████████████████████
-- migrations/006_checkout_methods.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 006: CHECKOUT METHODS & ORDER EXTENSIONS
-- ================================================================

-- 1. Añadir campos JSONB a la tabla store_settings para guardar los métodos habilitados por la tienda
ALTER TABLE public.store_settings 
  ADD COLUMN IF NOT EXISTS payment_methods JSONB DEFAULT '["Transferencia bancaria", "Efectivo", "Tarjeta"]'::jsonb,
  ADD COLUMN IF NOT EXISTS shipping_methods JSONB DEFAULT '["Delivery", "Retiro en tienda"]'::jsonb;

-- 2. Añadir campos TEXT a la tabla orders para guardar qué método eligió el cliente
ALTER TABLE public.orders 
  ADD COLUMN IF NOT EXISTS payment_method TEXT,
  ADD COLUMN IF NOT EXISTS shipping_method TEXT;

-- 3. Actualizar el RPC create_order_and_deduct_stock para aceptar los nuevos campos
DROP FUNCTION IF EXISTS public.create_order_and_deduct_stock(UUID, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, NUMERIC, NUMERIC);

CREATE OR REPLACE FUNCTION public.create_order_and_deduct_stock(
  p_store_id UUID,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_phone_country_code TEXT DEFAULT '+595',
  p_customer_email TEXT DEFAULT NULL,
  p_customer_city TEXT DEFAULT NULL,
  p_customer_neighborhood TEXT DEFAULT NULL,
  p_customer_address TEXT DEFAULT NULL,
  p_customer_notes TEXT DEFAULT NULL,
  p_items JSONB DEFAULT '[]',
  p_subtotal NUMERIC DEFAULT 0,
  p_total NUMERIC DEFAULT 0,
  p_payment_method TEXT DEFAULT NULL,
  p_shipping_method TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id UUID;
  v_item JSONB;
  v_customer_id UUID;

  v_product_id UUID;
  v_variant_id UUID;
  v_variant_id_str TEXT;
  v_quantity INT;

  v_product_store_id UUID;
  v_has_variants BOOLEAN;
  v_track_inventory BOOLEAN;
  v_allow_backorder BOOLEAN;
  v_stock_quantity INT;

  v_variant_product_id UUID;
  v_variant_stock INT;
BEGIN
  -- Validate active store
  IF NOT EXISTS (
    SELECT 1 FROM public.stores s
    WHERE s.id = p_store_id AND s.is_active = TRUE
  ) THEN
    RAISE EXCEPTION 'La tienda no existe o no está activa';
  END IF;

  -- Upsert Customer based on phone + store_id
  SELECT id INTO v_customer_id 
  FROM public.customers 
  WHERE store_id = p_store_id AND phone_number = p_customer_phone 
  LIMIT 1;

  IF v_customer_id IS NULL THEN
    INSERT INTO public.customers (
      store_id, full_name, phone_country_code, phone_number,
      email, address, neighborhood, city, notes
    ) VALUES (
      p_store_id, p_customer_name, p_phone_country_code, p_customer_phone,
      p_customer_email, p_customer_address, p_customer_neighborhood, p_customer_city, p_customer_notes
    ) RETURNING id INTO v_customer_id;
  ELSE
    UPDATE public.customers SET
      full_name = COALESCE(p_customer_name, full_name),
      email = COALESCE(p_customer_email, email),
      address = COALESCE(p_customer_address, address),
      neighborhood = COALESCE(p_customer_neighborhood, neighborhood),
      city = COALESCE(p_customer_city, city),
      updated_at = NOW()
    WHERE id = v_customer_id;
  END IF;

  -- Validate items
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El pedido no tiene items válidos';
  END IF;

  -- Create order with initial status 'new' and new checkout methods
  INSERT INTO public.orders (
    store_id, customer_id, customer_name, customer_phone, customer_email,
    customer_address, customer_notes, items, subtotal, total, status,
    payment_method, shipping_method
  )
  VALUES (
    p_store_id, v_customer_id, p_customer_name, p_customer_phone, p_customer_email,
    p_customer_address, p_customer_notes, p_items, p_subtotal, p_total, 'new',
    p_payment_method, p_shipping_method
  )
  RETURNING id INTO v_order_id;

  -- Loop through items and deduct stock
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_product_id := (v_item->>'product_id')::UUID;
    v_variant_id_str := v_item->>'variant_combination_id';
    v_quantity := (v_item->>'quantity')::INT;

    -- Validate quantity
    IF v_quantity <= 0 THEN
      RAISE EXCEPTION 'La cantidad del producto % debe ser mayor a 0', v_product_id;
    END IF;

    -- Get product info
    SELECT store_id, has_variants, track_inventory, allow_backorder, stock_quantity
    INTO v_product_store_id, v_has_variants, v_track_inventory, v_allow_backorder, v_stock_quantity
    FROM public.products
    WHERE id = v_product_id
    FOR UPDATE; -- Lock for update

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Producto % no encontrado', v_product_id;
    END IF;

    IF v_product_store_id <> p_store_id THEN
      RAISE EXCEPTION 'Producto % de otra tienda', v_product_id;
    END IF;

    -- Processing stock reduction
    IF v_track_inventory THEN
      IF v_has_variants THEN
        IF v_variant_id_str IS NULL OR v_variant_id_str = '' THEN
          RAISE EXCEPTION 'El producto % requiere variante', v_product_id;
        END IF;

        v_variant_id := v_variant_id_str::UUID;

        SELECT product_id, stock
        INTO v_variant_product_id, v_variant_stock
        FROM public.product_variant_combinations
        WHERE id = v_variant_id AND is_active = TRUE
        FOR UPDATE;

        IF NOT FOUND THEN
          RAISE EXCEPTION 'Variante % no encontrada o inactiva', v_variant_id;
        END IF;

        IF v_variant_product_id <> v_product_id THEN
          RAISE EXCEPTION 'Inconsistencia: variante % no de prod %', v_variant_id, v_product_id;
        END IF;

        IF NOT v_allow_backorder AND v_variant_stock < v_quantity THEN
          RAISE EXCEPTION 'Stock insuficiente var % (req %, disp %)', v_variant_id, v_quantity, v_variant_stock;
        END IF;

        -- Deduct variant stock
        UPDATE public.product_variant_combinations
        SET stock = stock - v_quantity
        WHERE id = v_variant_id;

      ELSE
        -- No variants
        IF NOT v_allow_backorder AND v_stock_quantity < v_quantity THEN
          RAISE EXCEPTION 'Stock insuficiente prod % (req %, disp %)', v_product_id, v_quantity, v_stock_quantity;
        END IF;

        -- Deduct main stock
        UPDATE public.products
        SET stock_quantity = stock_quantity - v_quantity
        WHERE id = v_product_id;
      END IF;
    END IF;
  END LOOP;

  RETURN v_order_id;
END;
$$;


-- ████████████████████████████████████████████████████████████████
-- migrations/006b_customers_backfill.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 006: CUSTOMERS BACKFILL (ROBUST VERSION)
-- ================================================================

-- Este script enlaza órdenes antiguas hacia sus clientes usando normalización extrema.
DO $$
DECLARE
  rec RECORD;
  v_inserted_id UUID;
  v_normalized_phone TEXT;
BEGIN
  FOR rec IN 
    SELECT store_id, customer_name, customer_phone, customer_email
    FROM public.orders
    WHERE customer_id IS NULL 
      AND customer_phone IS NOT NULL 
      AND customer_name IS NOT NULL
      AND trim(customer_phone) <> ''
    GROUP BY store_id, customer_phone, customer_name, customer_email
  LOOP
    v_inserted_id := NULL;
    v_normalized_phone := regexp_replace(rec.customer_phone, '\D', '', 'g');

    -- IGNORAR SI EL TELÉFONO ES PURO TEXTO O VACÍO DESPUÉS DE NORMALIZAR
    IF length(v_normalized_phone) > 0 THEN
      
      -- Detectamos si existe por limpieza de numero
      SELECT id INTO v_inserted_id 
      FROM public.customers 
      WHERE store_id = rec.store_id 
        AND regexp_replace(phone_number, '\D', '', 'g') = v_normalized_phone
      LIMIT 1;

      -- Búsqueda por e-mail normalizado si no hay match de celular (Fallback)
      IF v_inserted_id IS NULL AND rec.customer_email IS NOT NULL AND trim(rec.customer_email) != '' THEN
        SELECT id INTO v_inserted_id 
        FROM public.customers 
        WHERE store_id = rec.store_id 
          AND lower(trim(email)) = lower(trim(rec.customer_email))
        LIMIT 1;
      END IF;

      -- Si no habia por ningún lado, lo creamos silenciamente
      IF v_inserted_id IS NULL THEN
        INSERT INTO public.customers (
          store_id, 
          full_name, 
          phone_country_code, 
          phone_number, 
          email
        )
        VALUES (
          rec.store_id, 
          trim(rec.customer_name), 
          '+595', 
          trim(rec.customer_phone), 
          lower(trim(rec.customer_email))
        )
        RETURNING id INTO v_inserted_id;
      ELSE
        -- Update Suave para los registros históricos que emparejan
        UPDATE public.customers
        SET 
          full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(rec.customer_name), '')),
          email = COALESCE(NULLIF(TRIM(email), ''), NULLIF(lower(trim(rec.customer_email)), ''))
        WHERE id = v_inserted_id;
      END IF;
      
      -- Actualizar órdenes históricas huérfanas NORMALIZADAS
      UPDATE public.orders
      SET customer_id = v_inserted_id
      WHERE store_id = rec.store_id 
        AND customer_id IS NULL
        AND regexp_replace(customer_phone, '\D', '', 'g') = v_normalized_phone;

    END IF;
  END LOOP;
END $$;


-- ████████████████████████████████████████████████████████████████
-- migrations/007_admin_actions_log.sql
-- ████████████████████████████████████████████████████████████████

-- ============================================================
-- admin_actions_log — Auditoría de acciones críticas (FINAL)
-- ============================================================

CREATE TABLE IF NOT EXISTS public.admin_actions_log (
  id uuid NOT NULL DEFAULT extensions.uuid_generate_v4(),
  action text NOT NULL,
  store_id uuid NULL,
  performed_by uuid NULL,
  metadata jsonb NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT admin_actions_log_pkey PRIMARY KEY (id)
);

-- ============================================================
-- Foreign Keys (consistencia + no romper logs)
-- ============================================================

-- FK a stores (mantener logs aunque la tienda se elimine)
ALTER TABLE public.admin_actions_log
DROP CONSTRAINT IF EXISTS admin_actions_log_store_id_fkey;

ALTER TABLE public.admin_actions_log
ADD CONSTRAINT admin_actions_log_store_id_fkey
FOREIGN KEY (store_id)
REFERENCES public.stores(id)
ON DELETE SET NULL;

-- FK a usuarios (mantener logs aunque el usuario se elimine)
ALTER TABLE public.admin_actions_log
DROP CONSTRAINT IF EXISTS admin_actions_log_user_fkey;

ALTER TABLE public.admin_actions_log
ADD CONSTRAINT admin_actions_log_user_fkey
FOREIGN KEY (performed_by)
REFERENCES auth.users(id)
ON DELETE SET NULL;

-- ============================================================
-- RLS (Row Level Security)
-- ============================================================

ALTER TABLE public.admin_actions_log ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- Policies (reejecutables y seguras)
-- ============================================================

-- Limpieza previa
DROP POLICY IF EXISTS "Authenticated users can view admin action logs" ON public.admin_actions_log;
DROP POLICY IF EXISTS "Authenticated users can insert logs" ON public.admin_actions_log;

-- Lectura (puedes endurecer más adelante a solo super admin)
CREATE POLICY "Authenticated users can view admin action logs"
ON public.admin_actions_log
FOR SELECT
USING (auth.uid() IS NOT NULL);

-- Inserción (Server Action / backend)
CREATE POLICY "Authenticated users can insert logs"
ON public.admin_actions_log
FOR INSERT
WITH CHECK (auth.uid() IS NOT NULL);


-- ████████████████████████████████████████████████████████████████
-- migrations/008_coupons.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 008: BUSINESS / COUPONS AND CHECKOUT TRANSACTION
-- ================================================================

-- 1. Create Coupons Table
CREATE TABLE IF NOT EXISTS public.coupons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  code TEXT NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('percentage', 'fixed')),
  value NUMERIC NOT NULL CHECK (value > 0),
  min_purchase NUMERIC DEFAULT 0,
  max_uses INT DEFAULT NULL,
  current_uses INT DEFAULT 0,
  expires_at TIMESTAMP WITH TIME ZONE DEFAULT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE (store_id, code)
);

-- Index for fast lookup by code during checkout
CREATE INDEX IF NOT EXISTS idx_coupons_store_code ON public.coupons (store_id, code);

-- 2. Enhance Orders Table
ALTER TABLE public.orders 
  ADD COLUMN IF NOT EXISTS coupon_code TEXT,
  ADD COLUMN IF NOT EXISTS discount_amount NUMERIC DEFAULT 0;

-- 3. Replace the Checkout RPC function to handle coupon atomic validations
DROP FUNCTION IF EXISTS public.create_order_and_deduct_stock(UUID, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, NUMERIC, NUMERIC, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.create_order_and_deduct_stock(
  p_store_id UUID,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_phone_country_code TEXT DEFAULT '+595',
  p_customer_email TEXT DEFAULT NULL,
  p_customer_city TEXT DEFAULT NULL,
  p_customer_neighborhood TEXT DEFAULT NULL,
  p_customer_address TEXT DEFAULT NULL,
  p_customer_notes TEXT DEFAULT NULL,
  p_items JSONB DEFAULT '[]',
  p_subtotal NUMERIC DEFAULT 0,
  p_total NUMERIC DEFAULT 0,
  p_payment_method TEXT DEFAULT NULL,
  p_shipping_method TEXT DEFAULT NULL,
  p_coupon_code TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id UUID;
  v_item JSONB;
  v_customer_id UUID;

  v_product_id UUID;
  v_variant_id UUID;
  v_variant_id_str TEXT;
  v_quantity INT;

  v_product_store_id UUID;
  v_has_variants BOOLEAN;
  v_track_inventory BOOLEAN;
  v_allow_backorder BOOLEAN;
  v_stock_quantity INT;

  v_variant_product_id UUID;
  v_variant_stock INT;

  -- Coupon variables
  v_coupon_record RECORD;
  v_discount_amount NUMERIC := 0;
  v_final_total NUMERIC := p_total;
BEGIN
  -- Validate active store
  IF NOT EXISTS (
    SELECT 1 FROM public.stores s
    WHERE s.id = p_store_id AND s.is_active = TRUE
  ) THEN
    RAISE EXCEPTION 'La tienda no existe o no está activa';
  END IF;

  -- Upsert Customer based on phone + store_id
  SELECT id INTO v_customer_id 
  FROM public.customers 
  WHERE store_id = p_store_id AND phone_number = p_customer_phone 
  LIMIT 1;

  IF v_customer_id IS NULL THEN
    INSERT INTO public.customers (
      store_id, full_name, phone_country_code, phone_number,
      email, address, neighborhood, city, notes
    ) VALUES (
      p_store_id, p_customer_name, p_phone_country_code, p_customer_phone,
      p_customer_email, p_customer_address, p_customer_neighborhood, p_customer_city, p_customer_notes
    ) RETURNING id INTO v_customer_id;
  ELSE
    UPDATE public.customers SET
      full_name = COALESCE(p_customer_name, full_name),
      email = COALESCE(p_customer_email, email),
      address = COALESCE(p_customer_address, address),
      neighborhood = COALESCE(p_customer_neighborhood, neighborhood),
      city = COALESCE(p_customer_city, city),
      updated_at = NOW()
    WHERE id = v_customer_id;
  END IF;

  -- COUPON VALIDATION & CALCULATION
  IF p_coupon_code IS NOT NULL AND TRIM(p_coupon_code) <> '' THEN
    SELECT * INTO v_coupon_record 
    FROM public.coupons 
    WHERE store_id = p_store_id AND code = UPPER(TRIM(p_coupon_code)) 
    FOR UPDATE; -- Row-level lock to prevent concurrent abuse
    
    IF NOT FOUND THEN
      RAISE EXCEPTION 'El cupón "%" no existe.', p_coupon_code;
    END IF;
    
    IF NOT v_coupon_record.is_active THEN
      RAISE EXCEPTION 'El cupón "%" no está activo.', p_coupon_code;
    END IF;

    IF v_coupon_record.expires_at IS NOT NULL AND v_coupon_record.expires_at < NOW() THEN
      RAISE EXCEPTION 'El cupón "%" ha expirado.', p_coupon_code;
    END IF;

    IF v_coupon_record.min_purchase IS NOT NULL AND v_coupon_record.min_purchase > 0 AND p_subtotal < v_coupon_record.min_purchase THEN
      RAISE EXCEPTION 'El cupón "%" requiere una compra mínima de %.', p_coupon_code, v_coupon_record.min_purchase;
    END IF;

    IF v_coupon_record.max_uses IS NOT NULL AND v_coupon_record.current_uses >= v_coupon_record.max_uses THEN
      RAISE EXCEPTION 'El cupón "%" ha superado su límite de usos.', p_coupon_code;
    END IF;

    -- Calculate discount strictly over the subtotal (product prices)
    IF v_coupon_record.type = 'percentage' THEN
      v_discount_amount := ROUND((p_subtotal * (v_coupon_record.value / 100))::NUMERIC, 2);
    ELSIF v_coupon_record.type = 'fixed' THEN
      v_discount_amount := v_coupon_record.value;
    END IF;

    -- Avoid negative totals
    IF v_discount_amount > p_subtotal THEN
      v_discount_amount := p_subtotal;
    END IF;

    -- The new final total reflects the product discount
    v_final_total := p_total - v_discount_amount;
    IF v_final_total < 0 THEN
      v_final_total := 0;
    END IF;

    -- Atomically increment the usage counter
    UPDATE public.coupons 
    SET current_uses = current_uses + 1 
    WHERE id = v_coupon_record.id;
  END IF;

  -- Validate items
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El pedido no tiene items válidos';
  END IF;

  -- Create order with initial status 'new', checkout methods, and coupon data
  INSERT INTO public.orders (
    store_id, customer_id, customer_name, customer_phone, customer_email,
    customer_address, customer_notes, items, subtotal, total, status,
    payment_method, shipping_method, coupon_code, discount_amount
  )
  VALUES (
    p_store_id, v_customer_id, p_customer_name, p_customer_phone, p_customer_email,
    p_customer_address, p_customer_notes, p_items, p_subtotal, v_final_total, 'new',
    p_payment_method, p_shipping_method, NULLIF(UPPER(TRIM(p_coupon_code)), ''), v_discount_amount
  )
  RETURNING id INTO v_order_id;

  -- Loop through items and deduct stock
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_product_id := (v_item->>'product_id')::UUID;
    v_variant_id_str := v_item->>'variant_combination_id';
    v_quantity := (v_item->>'quantity')::INT;

    -- Validate quantity
    IF v_quantity <= 0 THEN
      RAISE EXCEPTION 'La cantidad del producto % debe ser mayor a 0', v_product_id;
    END IF;

    -- Get product info
    SELECT store_id, has_variants, track_inventory, allow_backorder, stock_quantity
    INTO v_product_store_id, v_has_variants, v_track_inventory, v_allow_backorder, v_stock_quantity
    FROM public.products
    WHERE id = v_product_id
    FOR UPDATE; -- Lock for update

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Producto % no encontrado', v_product_id;
    END IF;

    IF v_product_store_id <> p_store_id THEN
      RAISE EXCEPTION 'Producto % de otra tienda', v_product_id;
    END IF;

    -- Processing stock reduction
    IF v_track_inventory THEN
      IF v_has_variants THEN
        IF v_variant_id_str IS NULL OR v_variant_id_str = '' THEN
          RAISE EXCEPTION 'El producto % requiere variante', v_product_id;
        END IF;

        v_variant_id := v_variant_id_str::UUID;

        SELECT product_id, stock
        INTO v_variant_product_id, v_variant_stock
        FROM public.product_variant_combinations
        WHERE id = v_variant_id AND is_active = TRUE
        FOR UPDATE;

        IF NOT FOUND THEN
          RAISE EXCEPTION 'Variante % no encontrada o inactiva', v_variant_id;
        END IF;

        IF v_variant_product_id <> v_product_id THEN
          RAISE EXCEPTION 'Inconsistencia: variante % no de prod %', v_variant_id, v_product_id;
        END IF;

        IF NOT v_allow_backorder AND v_variant_stock < v_quantity THEN
          RAISE EXCEPTION 'Stock insuficiente var % (req %, disp %)', v_variant_id, v_quantity, v_variant_stock;
        END IF;

        -- Deduct variant stock
        UPDATE public.product_variant_combinations
        SET stock = stock - v_quantity
        WHERE id = v_variant_id;

      ELSE
        -- No variants
        IF NOT v_allow_backorder AND v_stock_quantity < v_quantity THEN
          RAISE EXCEPTION 'Stock insuficiente prod % (req %, disp %)', v_product_id, v_quantity, v_stock_quantity;
        END IF;

        -- Deduct main stock
        UPDATE public.products
        SET stock_quantity = stock_quantity - v_quantity
        WHERE id = v_product_id;
      END IF;
    END IF;
  END LOOP;

  RETURN v_order_id;
END;
$$;


-- ████████████████████████████████████████████████████████████████
-- migrations/008b_coupons_rls.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
  -- MIGRATION 008b: COUPONS STRICT RLS & PUBLIC VALIDATION RPC
  -- ================================================================

  ALTER TABLE public.coupons ENABLE ROW LEVEL SECURITY;

  -- 1. Índice funcional y optimizado
  CREATE INDEX IF NOT EXISTS idx_coupons_code_upper
  ON public.coupons (store_id, UPPER(TRIM(code)));

  -- 2. Políticas de Dashboard (Dashboard)
  -- Cualquier propietario de tienda puede crear, ver y editar SUS propios cupones
  -- Se agrega WITH CHECK explícito para asegurar de que no modifique o inserte ajenos.
  DROP POLICY IF EXISTS "Public Read Active Coupons" ON public.coupons;
  DROP POLICY IF EXISTS "Store Owners Full Access Coupons" ON public.coupons;

  CREATE POLICY "Store Owners Full Access Coupons"
  ON public.coupons
  FOR ALL
  USING (
    EXISTS (SELECT 1 FROM stores WHERE stores.id = coupons.store_id AND stores.owner_id = auth.uid())
  )
  WITH CHECK (
    EXISTS (SELECT 1 FROM stores WHERE stores.id = coupons.store_id AND stores.owner_id = auth.uid())
  );

  -- Nota de Seguridad Frontal: 
  -- NO SE CREAN POLÍTICAS PÚBLICAS PARA LA TABLA COUPONS. 
  -- Cero acceso directo desde el frontend para evitar enumeración. 
  -- Toda consulta de "Usuario final" debe pasar por el RPC de abajo.


  -- 2. RPC Público para Validar Cupón de forma controlada (Zero-Knowledge real)
  -- Firma controlada para proteger lógica de cupones desde un cliente anon.
  DROP FUNCTION IF EXISTS public.validate_coupon_public(UUID, TEXT, NUMERIC);

  CREATE OR REPLACE FUNCTION public.validate_coupon_public(
    p_store_id UUID,
    p_code TEXT,
    p_subtotal NUMERIC
  )
  RETURNS JSONB
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = public
  AS $$
  DECLARE
    v_coupon RECORD;
    v_discount NUMERIC := 0;
  BEGIN
    -- Intentamos buscar el cupón exacto limitando por store y codigo sin exponer la lista completa
    SELECT * INTO v_coupon 
    FROM public.coupons 
    WHERE store_id = p_store_id AND code = UPPER(TRIM(p_code))
    LIMIT 1;

    IF NOT FOUND THEN
      RETURN jsonb_build_object('valid', false, 'message', 'Cupón inválido o inexistente');
    END IF;

    IF NOT v_coupon.is_active THEN
      RETURN jsonb_build_object('valid', false, 'message', 'Este cupón no está activo');
    END IF;

    IF v_coupon.expires_at IS NOT NULL AND v_coupon.expires_at < NOW() THEN
      RETURN jsonb_build_object('valid', false, 'message', 'Este cupón ha expirado');
    END IF;

    IF v_coupon.min_purchase IS NOT NULL AND v_coupon.min_purchase > 0 AND p_subtotal < v_coupon.min_purchase THEN
      RETURN jsonb_build_object('valid', false, 'min_purchase', v_coupon.min_purchase, 'message', 'minimum_not_met');
    END IF;

    IF v_coupon.max_uses IS NOT NULL AND v_coupon.current_uses >= v_coupon.max_uses THEN
      RETURN jsonb_build_object('valid', false, 'message', 'Este cupón ha superado su límite de usos');
    END IF;

    -- Calcular el descuento estimativo solo como cortesía de UI
    IF v_coupon.type = 'percentage' THEN
      v_discount := ROUND((p_subtotal * (v_coupon.value / 100))::NUMERIC, 2);
    ELSIF v_coupon.type = 'fixed' THEN
      v_discount := v_coupon.value;
    END IF;

    IF v_discount > p_subtotal THEN
      v_discount := p_subtotal;
    END IF;

    RETURN jsonb_build_object(
      'valid', true,
      'code', v_coupon.code,
      'type', v_coupon.type,
      'calculated_discount', v_discount,
      'message', '¡Cupón aplicado correctamente!'
    );
  END;
  $$;


-- ████████████████████████████████████████████████████████████████
-- migrations/009_phase4b_iteration1.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 009: PHASE 4B ITERATION 1 (BACKEND / DATABASE CORE)
-- ================================================================
-- Scope (Iteration 1 only):
-- 1) Core order statuses
-- 2) Status timeline/history
-- 3) Public tracking (basic)
-- 4) WhatsApp auto notifications for key states:
--    confirmed, in_transit, delivered
--
-- Guardrails:
-- - Do not modify checkout RPC flow
-- - Do not modify coupon logic
-- - Keep idempotent and simple

-- Preflight dependency check
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_proc
    WHERE proname = 'has_store_access'
      AND pg_function_is_visible(oid)
  ) THEN
    RAISE EXCEPTION 'Dependencia faltante: public.has_store_access(uuid, uuid)';
  END IF;
END $$;

-- ------------------------------------------------
-- 1) Extend orders table for Iteration 1
-- ------------------------------------------------
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS status_updated_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS tracking_token text,
  ADD COLUMN IF NOT EXISTS last_whatsapp_status_enqueued text,
  ADD COLUMN IF NOT EXISTS last_whatsapp_enqueued_at timestamptz;

-- Backfill tracking token for old rows
UPDATE public.orders
SET tracking_token = lower(replace(gen_random_uuid()::text, '-', ''))
WHERE tracking_token IS NULL;

-- enforce non-null after backfill
ALTER TABLE public.orders
  ALTER COLUMN tracking_token SET NOT NULL;

-- unique token to avoid public URL collisions
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'orders_tracking_token_key'
  ) THEN
    ALTER TABLE public.orders
      ADD CONSTRAINT orders_tracking_token_key UNIQUE (tracking_token);
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_orders_store_status_created
  ON public.orders (store_id, status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_orders_tracking_token
  ON public.orders (tracking_token);

-- widen status check without breaking existing data/flow
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'orders_status_check'
  ) THEN
    ALTER TABLE public.orders DROP CONSTRAINT orders_status_check;
  END IF;
END $$;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_status_check
  CHECK (
    status = ANY (
      ARRAY[
        'new',
        'confirmed',
        'processing',
        'in_transit',
        'delivered',
        'completed',
        'cancelled'
      ]
    )
  );

-- ------------------------------------------------
-- 2) Order status history (timeline)
-- ------------------------------------------------
CREATE TABLE IF NOT EXISTS public.order_status_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id uuid NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  from_status text,
  to_status text NOT NULL,
  changed_by uuid,
  change_reason text,
  notification_enqueued boolean NOT NULL DEFAULT false,
  notification_sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT order_status_history_to_status_check
    CHECK (
      to_status = ANY (
        ARRAY[
          'new',
          'confirmed',
          'processing',
          'in_transit',
          'delivered',
          'completed',
          'cancelled'
        ]
      )
    )
);

CREATE INDEX IF NOT EXISTS idx_order_status_history_order_created
  ON public.order_status_history (order_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_order_status_history_store_created
  ON public.order_status_history (store_id, created_at DESC);

-- ------------------------------------------------
-- 3) Minimal outbound messages queue (Iteration 1)
-- ------------------------------------------------
CREATE TABLE IF NOT EXISTS public.outbound_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id uuid NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  order_id uuid REFERENCES public.orders(id) ON DELETE CASCADE,
  channel text NOT NULL,
  recipient text NOT NULL,
  template_key text NOT NULL,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  dedupe_key text,
  status text NOT NULL DEFAULT 'queued',
  attempts integer NOT NULL DEFAULT 0,
  last_error text,
  scheduled_at timestamptz NOT NULL DEFAULT now(),
  sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT outbound_messages_channel_check CHECK (channel IN ('whatsapp')),
  CONSTRAINT outbound_messages_status_check CHECK (status IN ('queued', 'sent', 'failed', 'skipped'))
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_outbound_messages_dedupe_key
  ON public.outbound_messages (dedupe_key)
  WHERE dedupe_key IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_outbound_messages_status_schedule
  ON public.outbound_messages (status, scheduled_at ASC);

-- ------------------------------------------------
-- 4) RLS / security
-- ------------------------------------------------
ALTER TABLE public.order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.outbound_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Store members can view order status history" ON public.order_status_history;
CREATE POLICY "Store members can view order status history"
  ON public.order_status_history FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Store members can insert order status history" ON public.order_status_history;
CREATE POLICY "Store members can insert order status history"
  ON public.order_status_history FOR INSERT
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Store members can update order status history" ON public.order_status_history;
CREATE POLICY "Store members can update order status history"
  ON public.order_status_history FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Service role manages outbound messages" ON public.outbound_messages;
CREATE POLICY "Service role manages outbound messages"
  ON public.outbound_messages FOR ALL
  USING (auth.role() = 'service_role')
  WITH CHECK (auth.role() = 'service_role');

DROP POLICY IF EXISTS "Store members can read outbound messages" ON public.outbound_messages;
CREATE POLICY "Store members can read outbound messages"
  ON public.outbound_messages FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

-- ------------------------------------------------
-- 5) RPCs (Iteration 1)
-- ------------------------------------------------

-- Public tracking RPC (minimal data exposure)
DROP FUNCTION IF EXISTS public.get_order_tracking_public(text);
CREATE OR REPLACE FUNCTION public.get_order_tracking_public(
  p_tracking_token text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_timeline jsonb;
  v_item_count integer;
BEGIN
  SELECT o.*
  INTO v_order
  FROM public.orders o
  JOIN public.stores s ON s.id = o.store_id
  WHERE o.tracking_token = trim(p_tracking_token)
    AND s.is_active = true
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'found', false,
      'message', 'Tracking no encontrado'
    );
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'from_status', h.from_status,
        'to_status', h.to_status,
        'created_at', h.created_at
      )
      ORDER BY h.created_at ASC
    ),
    '[]'::jsonb
  )
  INTO v_timeline
  FROM public.order_status_history h
  WHERE h.order_id = v_order.id;

  v_item_count := CASE
    WHEN jsonb_typeof(v_order.items) = 'array' THEN jsonb_array_length(v_order.items)
    ELSE 0
  END;

  RETURN jsonb_build_object(
    'found', true,
    'order_code', upper(substr(replace(v_order.id::text, '-', ''), 1, 8)),
    'status', v_order.status,
    'status_updated_at', v_order.status_updated_at,
    'tracking_token', v_order.tracking_token,
    'subtotal', v_order.subtotal,
    'total', v_order.total,
    'item_count', v_item_count,
    'shipping_method', v_order.shipping_method,
    'created_at', v_order.created_at,
    'timeline', v_timeline
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_order_tracking_public(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_order_tracking_public(text) TO anon, authenticated, service_role;

-- Dashboard timeline RPC
DROP FUNCTION IF EXISTS public.get_order_timeline(uuid);
CREATE OR REPLACE FUNCTION public.get_order_timeline(
  p_order_id uuid
)
RETURNS TABLE (
  id uuid,
  from_status text,
  to_status text,
  changed_by uuid,
  change_reason text,
  notification_enqueued boolean,
  notification_sent_at timestamptz,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_store_id uuid;
BEGIN
  SELECT o.store_id
  INTO v_store_id
  FROM public.orders o
  WHERE o.id = p_order_id;

  IF v_store_id IS NULL THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;

  IF auth.uid() IS NULL OR NOT public.has_store_access(v_store_id, auth.uid()) THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  RETURN QUERY
  SELECT
    h.id,
    h.from_status,
    h.to_status,
    h.changed_by,
    h.change_reason,
    h.notification_enqueued,
    h.notification_sent_at,
    h.created_at
  FROM public.order_status_history h
  WHERE h.order_id = p_order_id
  ORDER BY h.created_at DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_order_timeline(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_order_timeline(uuid) TO authenticated, service_role;

-- Status transition + WhatsApp enqueue (key statuses only)
DROP FUNCTION IF EXISTS public.update_order_status(uuid, text, text);
CREATE OR REPLACE FUNCTION public.update_order_status(
  p_order_id uuid,
  p_new_status text,
  p_reason text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_old_status text;
  v_should_enqueue boolean := false;
  v_template_key text;
  v_dedupe_key text;
BEGIN
  -- lock order row to avoid races / duplicates
  SELECT *
  INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;

  IF auth.uid() IS NULL OR NOT public.has_store_access(v_order.store_id, auth.uid()) THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  p_new_status := lower(trim(p_new_status));
  v_old_status := v_order.status;

  IF p_new_status = '' OR p_new_status IS NULL THEN
    RAISE EXCEPTION 'Estado inválido';
  END IF;

  IF p_new_status NOT IN ('new', 'confirmed', 'processing', 'in_transit', 'delivered', 'completed', 'cancelled') THEN
    RAISE EXCEPTION 'Estado no permitido: %', p_new_status;
  END IF;

  IF p_new_status = v_old_status THEN
    RETURN jsonb_build_object(
      'ok', true,
      'order_id', v_order.id,
      'from_status', v_old_status,
      'to_status', p_new_status,
      'changed', false,
      'message_enqueued', false
    );
  END IF;

  -- transition matrix (simple + compatible with existing statuses)
  IF NOT (
    (v_old_status = 'new'        AND p_new_status IN ('confirmed', 'cancelled')) OR
    (v_old_status = 'confirmed'  AND p_new_status IN ('processing', 'in_transit', 'delivered', 'cancelled')) OR
    (v_old_status = 'processing' AND p_new_status IN ('in_transit', 'delivered', 'cancelled')) OR
    (v_old_status = 'in_transit' AND p_new_status IN ('delivered', 'cancelled')) OR
    (v_old_status = 'delivered'  AND p_new_status IN ('completed', 'cancelled')) OR
    (v_old_status = 'completed'  AND p_new_status IN ('cancelled'))
  ) THEN
    RAISE EXCEPTION 'Transición inválida: % -> %', v_old_status, p_new_status;
  END IF;

  UPDATE public.orders
  SET
    status = p_new_status,
    status_updated_at = now(),
    updated_at = now()
  WHERE id = v_order.id;

  IF p_new_status IN ('confirmed', 'in_transit', 'delivered') THEN
    v_should_enqueue := true;
    v_template_key := 'order_' || p_new_status;
    v_dedupe_key := 'order_status:' || v_order.id::text || ':' || p_new_status;

    INSERT INTO public.outbound_messages (
      store_id,
      order_id,
      channel,
      recipient,
      template_key,
      payload,
      dedupe_key,
      status,
      scheduled_at
    )
    VALUES (
      v_order.store_id,
      v_order.id,
      'whatsapp',
      v_order.customer_phone,
      v_template_key,
      jsonb_build_object(
        'order_id', v_order.id,
        'order_code', upper(substr(replace(v_order.id::text, '-', ''), 1, 8)),
        'from_status', v_old_status,
        'to_status', p_new_status,
        'tracking_token', v_order.tracking_token
      ),
      v_dedupe_key,
      'queued',
      now()
    )
    ON CONFLICT (dedupe_key) DO NOTHING;

    UPDATE public.orders
    SET
      last_whatsapp_status_enqueued = p_new_status,
      last_whatsapp_enqueued_at = now()
    WHERE id = v_order.id;
  END IF;

  INSERT INTO public.order_status_history (
    store_id,
    order_id,
    from_status,
    to_status,
    changed_by,
    change_reason,
    notification_enqueued,
    notification_sent_at,
    created_at
  )
  VALUES (
    v_order.store_id,
    v_order.id,
    v_old_status,
    p_new_status,
    auth.uid(),
    NULLIF(trim(p_reason), ''),
    v_should_enqueue,
    NULL,
    now()
  );

  RETURN jsonb_build_object(
    'ok', true,
    'order_id', v_order.id,
    'from_status', v_old_status,
    'to_status', p_new_status,
    'changed', true,
    'message_enqueued', v_should_enqueue
  );
END;
$$;

REVOKE ALL ON FUNCTION public.update_order_status(uuid, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_order_status(uuid, text, text) TO authenticated, service_role;

-- ------------------------------------------------
-- 6) Bootstrap initial history for existing orders
-- ------------------------------------------------
INSERT INTO public.order_status_history (
  store_id,
  order_id,
  from_status,
  to_status,
  changed_by,
  change_reason,
  notification_enqueued,
  notification_sent_at,
  created_at
)
SELECT
  o.store_id,
  o.id,
  NULL,
  o.status,
  NULL,
  'bootstrap_initial_status',
  false,
  NULL,
  o.created_at
FROM public.orders o
WHERE NOT EXISTS (
  SELECT 1
  FROM public.order_status_history h
  WHERE h.order_id = o.id
);


-- ████████████████████████████████████████████████████████████████
-- migrations/010_rls_hardening.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 010: RLS Hardening + Storage Multi-Tenant Isolation
-- ================================================================
-- This migration hardens existing RLS policies for categories and
-- products to require the parent store to be active, and tightens
-- storage policies to enforce {store_id}/ path prefix ownership.
--
-- Safe to run against existing database — uses DROP POLICY IF EXISTS
-- before CREATE POLICY to avoid conflicts.
-- ================================================================

-- ── 1. HARDEN CATEGORIES RLS ────────────────────────────────────
-- Before: any public user could read categories where is_active = TRUE,
-- even if the owning store was deactivated.
-- After: also requires store.is_active = TRUE.

DROP POLICY IF EXISTS "Public can view categories" ON categories;
CREATE POLICY "Public can view categories"
  ON categories FOR SELECT
  USING (
    is_active = TRUE
    AND EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = categories.store_id AND s.is_active = TRUE
    )
  );


-- ── 2. HARDEN PRODUCTS RLS ──────────────────────────────────────
-- Before: any public user could read products where visibility = 'visible',
-- even if the owning store was deactivated.
-- After: also requires store.is_active = TRUE.

DROP POLICY IF EXISTS "Public can view visible products" ON products;
CREATE POLICY "Public can view visible products"
  ON products FOR SELECT
  USING (
    visibility = 'visible'
    AND EXISTS (
      SELECT 1 FROM public.stores s
      WHERE s.id = products.store_id AND s.is_active = TRUE
    )
  );


-- ── 3. HARDEN STORAGE: UPLOAD ───────────────────────────────────
-- Before: any authenticated user could upload to product-images bucket.
-- After: user must have store access matching the {store_id}/ path prefix.
--
-- ⚠️  MANDATORY PATH CONVENTION:
--     All uploads MUST use path: {store_id}/{filename}
--     Example: "a1b2c3d4-e5f6-.../1712345678-0.jpg"
--     The first folder segment is extracted and cast to UUID.
--     If the path is flat (no folder) or the prefix is not a valid UUID,
--     the policy will DENY the operation silently.
--
-- This is enforced in ProductForm.tsx line 272:
--     const path = `${storeId}/${Date.now()}-${index}.${ext}`;

DROP POLICY IF EXISTS "Authenticated users can upload product images" ON storage.objects;
DROP POLICY IF EXISTS "Store owners can upload product images" ON storage.objects;
CREATE POLICY "Store owners can upload product images"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'product-images'
    AND auth.role() = 'authenticated'
    -- Guard: path must have at least one folder segment
    AND array_length(storage.foldername(name), 1) >= 1
    -- Guard: first segment must be a valid UUID (store_id)
    AND (storage.foldername(name))[1]::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    -- Ownership: user must have access to that store
    AND public.has_store_access(
      (storage.foldername(name))[1]::uuid,
      auth.uid()
    )
  );


-- ── 4. HARDEN STORAGE: DELETE ───────────────────────────────────
-- Before: any authenticated user could delete any file in product-images.
-- After: user must have store access matching the {store_id}/ path prefix.
-- Same defensive guards as upload above.

DROP POLICY IF EXISTS "Users can delete own product images" ON storage.objects;
DROP POLICY IF EXISTS "Store owners can delete own images" ON storage.objects;
CREATE POLICY "Store owners can delete own images"
  ON storage.objects FOR DELETE
  USING (
    bucket_id = 'product-images'
    AND auth.uid() IS NOT NULL
    -- Guard: path must have at least one folder segment
    AND array_length(storage.foldername(name), 1) >= 1
    -- Guard: first segment must be a valid UUID
    AND (storage.foldername(name))[1]::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    -- Ownership: user must have access to that store
    AND public.has_store_access(
      (storage.foldername(name))[1]::uuid,
      auth.uid()
    )
  );


-- ████████████████████████████████████████████████████████████████
-- migrations/011_image_ratio.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 011: Product Image Aspect Ratio Setting
-- ================================================================
-- Adds a configurable aspect ratio for product images in storefront.
-- Options: '1:1' (square) or '4:5' (Instagram-style).
-- Default: '4:5' (established by Minimal template).
-- ================================================================

ALTER TABLE public.store_settings
ADD COLUMN IF NOT EXISTS product_image_ratio text NOT NULL DEFAULT '4:5';


-- ████████████████████████████████████████████████████████████████
-- migrations/012_stores_rls_fix.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 012: Fix RLS policies for stores and related tables
-- ================================================================
-- Covers: stores, store_settings, store_sections_visibility, store_branding
-- Safe to re-run: uses DROP POLICY IF EXISTS before each CREATE POLICY
-- ================================================================

-- ── 0. has_store_access already exists — no changes needed ──────
-- The function public.has_store_access(uuid,uuid) is present in the DB
-- with existing dependent policies. We skip recreation to avoid
-- cascading drops.

-- ================================================================
-- 1. STORES
-- ================================================================
ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;

-- Owners can read their own store
DROP POLICY IF EXISTS "Owners can view own store" ON public.stores;
CREATE POLICY "Owners can view own store"
  ON public.stores FOR SELECT
  USING (auth.uid() = owner_id);

-- Authenticated users can create their own store
DROP POLICY IF EXISTS "Authenticated users can create store" ON public.stores;
CREATE POLICY "Authenticated users can create store"
  ON public.stores FOR INSERT
  WITH CHECK (auth.uid() = owner_id);

-- Owners can update their own store
DROP POLICY IF EXISTS "Owners can update own store" ON public.stores;
CREATE POLICY "Owners can update own store"
  ON public.stores FOR UPDATE
  USING (auth.uid() = owner_id)
  WITH CHECK (auth.uid() = owner_id);

-- Owners can delete their own store
DROP POLICY IF EXISTS "Owners can delete own store" ON public.stores;
CREATE POLICY "Owners can delete own store"
  ON public.stores FOR DELETE
  USING (auth.uid() = owner_id);


-- ================================================================
-- 2. STORE_SETTINGS
-- ================================================================
ALTER TABLE public.store_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owners can view own store_settings" ON public.store_settings;
CREATE POLICY "Owners can view own store_settings"
  ON public.store_settings FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can insert store_settings" ON public.store_settings;
CREATE POLICY "Owners can insert store_settings"
  ON public.store_settings FOR INSERT
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can update store_settings" ON public.store_settings;
CREATE POLICY "Owners can update store_settings"
  ON public.store_settings FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));


-- ================================================================
-- 3. STORE_SECTIONS_VISIBILITY
-- ================================================================
ALTER TABLE public.store_sections_visibility ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owners can view store_sections_visibility" ON public.store_sections_visibility;
CREATE POLICY "Owners can view store_sections_visibility"
  ON public.store_sections_visibility FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can insert store_sections_visibility" ON public.store_sections_visibility;
CREATE POLICY "Owners can insert store_sections_visibility"
  ON public.store_sections_visibility FOR INSERT
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can update store_sections_visibility" ON public.store_sections_visibility;
CREATE POLICY "Owners can update store_sections_visibility"
  ON public.store_sections_visibility FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));


-- ================================================================
-- 4. STORE_BRANDING
-- ================================================================
ALTER TABLE public.store_branding ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owners can view store_branding" ON public.store_branding;
CREATE POLICY "Owners can view store_branding"
  ON public.store_branding FOR SELECT
  USING (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can insert store_branding" ON public.store_branding;
CREATE POLICY "Owners can insert store_branding"
  ON public.store_branding FOR INSERT
  WITH CHECK (public.has_store_access(store_id, auth.uid()));

DROP POLICY IF EXISTS "Owners can update store_branding" ON public.store_branding;
CREATE POLICY "Owners can update store_branding"
  ON public.store_branding FOR UPDATE
  USING (public.has_store_access(store_id, auth.uid()))
  WITH CHECK (public.has_store_access(store_id, auth.uid()));


-- ================================================================
-- 5. PUBLIC READ for storefront (stores table)
-- ================================================================
-- The storefront at /store/[slug] needs to read the store by slug
-- without auth. This is safe — only reads public store data.

DROP POLICY IF EXISTS "Public can view active stores" ON public.stores;
CREATE POLICY "Public can view active stores"
  ON public.stores FOR SELECT
  USING (is_active = true);

-- Note: this creates a second SELECT policy on stores.
-- Supabase uses OR between policies of the same command type,
-- so owners can see their store (active or not) AND
-- the public can see active stores. Both policies apply.


-- ████████████████████████████████████████████████████████████████
-- migrations/013_stores_admin_fields.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 013: Add admin suspension fields to stores
-- ================================================================

ALTER TABLE public.stores
  ADD COLUMN IF NOT EXISTS disabled_reason  text,
  ADD COLUMN IF NOT EXISTS disabled_at      timestamptz;

-- When a store is reactivated, clear the reason and date
-- This is handled at the application level in the server action.


-- ████████████████████████████████████████████████████████████████
-- migrations/014_create_store_complete.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- Migration 014: Atomic store creation RPC + data repair
-- ================================================================
-- Purpose:
--   1. Create RPC create_store_complete() for atomic store creation
--   2. Restrict execution to service_role only (never from browser)
--   3. Repair any existing stores with missing related records
-- ================================================================

-- ================================================================
-- 1. RPC: create_store_complete
-- ================================================================
-- Creates a store with ALL required related records in a single
-- atomic transaction. If any step fails, nothing is committed.
--
-- Security model:
--   - SECURITY DEFINER: runs as DB owner, bypasses RLS
--   - SET search_path = public: prevents search_path injection
--   - EXECUTE restricted to service_role only (see REVOKE below)
--   - Only callable from Server Actions via admin client
-- ================================================================

CREATE OR REPLACE FUNCTION public.create_store_complete(
  p_owner_id uuid,
  p_name text,
  p_slug text,
  p_description text DEFAULT NULL,
  p_currency text DEFAULT 'Gs',
  p_whatsapp text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_store_id uuid;
BEGIN
  -- ── Input validation ────────────────────────────────────────────
  IF p_owner_id IS NULL THEN
    RAISE EXCEPTION 'INVALID_INPUT: owner_id is required';
  END IF;

  IF p_name IS NULL OR btrim(p_name) = '' THEN
    RAISE EXCEPTION 'INVALID_INPUT: Store name is required';
  END IF;

  IF p_slug IS NULL OR btrim(p_slug) = '' THEN
    RAISE EXCEPTION 'INVALID_INPUT: Store slug is required';
  END IF;

  -- ── Prevent duplicate stores per user ───────────────────────────
  IF EXISTS (SELECT 1 FROM public.stores WHERE owner_id = p_owner_id) THEN
    RAISE EXCEPTION 'USER_ALREADY_HAS_STORE';
  END IF;

  -- ── 1. Create store ─────────────────────────────────────────────
  INSERT INTO public.stores (name, slug, description, owner_id, plan, is_active)
  VALUES (
    btrim(p_name),
    btrim(p_slug),
    nullif(btrim(coalesce(p_description, '')), ''),
    p_owner_id,
    'free',
    true
  )
  RETURNING id INTO v_store_id;

  -- ── 2. Create store_settings ────────────────────────────────────
  -- Uses schema defaults for template ('modern'), colors, etc.
  INSERT INTO public.store_settings (
    store_id, currency, whatsapp_number, template, primary_color, secondary_color
  ) VALUES (
    v_store_id,
    coalesce(nullif(btrim(coalesce(p_currency, '')), ''), 'Gs'),
    nullif(btrim(coalesce(p_whatsapp, '')), ''),
    'modern',       -- schema default
    '#2563eb',      -- schema default
    '#7c3aed'       -- schema default
  );

  -- ── 3. Create default section visibility ────────────────────────
  INSERT INTO public.store_sections_visibility (store_id, section, is_visible, sort_order)
  VALUES
    (v_store_id, 'hero_banner',            true, 0),
    (v_store_id, 'featured_categories',    true, 1),
    (v_store_id, 'featured_products',      true, 2),
    (v_store_id, 'main_catalog',           true, 3),
    (v_store_id, 'promo_banner',           true, 4),
    (v_store_id, 'recommended_products',   true, 5);

  -- ── 4. Create empty branding record ─────────────────────────────
  -- footer defaults come from column DEFAULTs ('Productos', 'Contacto')
  INSERT INTO public.store_branding (store_id) VALUES (v_store_id);

  -- ── 5. Register owner as store member ───────────────────────────
  INSERT INTO public.store_members (store_id, user_id, role)
  VALUES (v_store_id, p_owner_id, 'owner');

  RETURN v_store_id;
END;
$$;

-- ── Restrict execution: only service_role can call this ───────────
-- This prevents any browser client (anon/authenticated) from calling
-- the function directly. It can ONLY be invoked from Server Actions
-- using the admin client (SUPABASE_SERVICE_ROLE_KEY).
REVOKE EXECUTE ON FUNCTION public.create_store_complete(uuid, text, text, text, text, text)
  FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_store_complete(uuid, text, text, text, text, text)
  TO service_role;


-- ================================================================
-- 2. REPAIR: Fix existing stores with missing related records
-- ================================================================
-- All queries use LEFT JOIN ... WHERE IS NULL pattern to be
-- idempotent — safe to run multiple times without duplicating data.
-- UNIQUE constraints provide an additional safety net.
-- ================================================================

-- ── 2a. Repair missing store_settings ─────────────────────────────
-- store_settings has UNIQUE(store_id), so duplicates are impossible.
INSERT INTO public.store_settings (store_id, currency, template, primary_color, secondary_color)
SELECT s.id, 'Gs', 'modern', '#2563eb', '#7c3aed'
FROM public.stores s
LEFT JOIN public.store_settings ss ON ss.store_id = s.id
WHERE ss.id IS NULL;

-- ── 2b. Repair missing store_branding ─────────────────────────────
-- store_branding has UNIQUE(store_id), so duplicates are impossible.
INSERT INTO public.store_branding (store_id)
SELECT s.id
FROM public.stores s
LEFT JOIN public.store_branding sb ON sb.store_id = s.id
WHERE sb.id IS NULL;

-- ── 2c. Repair missing store_sections_visibility ──────────────────
-- Has UNIQUE(store_id, section), so only truly missing sections
-- are inserted. Existing sections are preserved as-is.
INSERT INTO public.store_sections_visibility (store_id, section, is_visible, sort_order)
SELECT s.id, sec.section, true, sec.sort_order
FROM public.stores s
CROSS JOIN (VALUES
  ('hero_banner',            0),
  ('featured_categories',    1),
  ('featured_products',      2),
  ('main_catalog',           3),
  ('promo_banner',           4),
  ('recommended_products',   5)
) AS sec(section, sort_order)
LEFT JOIN public.store_sections_visibility ssv
  ON ssv.store_id = s.id AND ssv.section = sec.section
WHERE ssv.id IS NULL;

-- ── 2d. Repair missing owner in store_members ─────────────────────
-- Has UNIQUE(store_id, user_id), so duplicates are impossible.
INSERT INTO public.store_members (store_id, user_id, role)
SELECT s.id, s.owner_id, 'owner'
FROM public.stores s
LEFT JOIN public.store_members sm
  ON sm.store_id = s.id AND sm.user_id = s.owner_id
WHERE sm.id IS NULL;


-- ████████████████████████████████████████████████████████████████
-- migrations/015_admin_overview_rpc.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- Migration 015: Admin overview RPC
-- ================================================================
-- Purpose:
--   Replace the two full-table fetches (all stores + all orders) in
--   admin/page.tsx with a single SQL function that returns all the
--   data needed for the overview dashboard in one round-trip.
--
-- Performance:
--   Before: O(stores) + O(orders) rows sent over the network, then
--           aggregated in JavaScript via a Map.
--   After:  One RPC call returning a small jsonb blob (~1-2 KB).
--
-- Design decisions:
--   · SECURITY INVOKER (default): service_role already bypasses RLS;
--     elevating to DEFINER would grant more privilege than needed.
--   · SET search_path = public: prevents search-path injection attacks
--     regardless of invoker mode.
--   · RETURNS jsonb: binary storage, consistent with PostgREST internals.
--   · status != 'cancelled': safe because orders.status is NOT NULL
--     (NOT NULL + CHECK constraint) — identical to IS DISTINCT FROM here.
--   · "new_stores_this_month" uses date_trunc('month', now()) = calendar
--     month, matching the UI label "Nuevas este mes".
--
-- Caller:  Server-only via createAdminClient() (service_role key).
--          Never call this from the browser client.
-- ================================================================

CREATE OR REPLACE FUNCTION get_admin_overview()
RETURNS jsonb
LANGUAGE sql
SET search_path = public
AS $$
  WITH store_order_stats AS (
    -- Aggregate order data per store in a single pass.
    -- Excludes cancelled orders (orders.status is NOT NULL + CHECK,
    -- so != 'cancelled' is safe without IS DISTINCT FROM).
    SELECT
      store_id,
      count(*)::int                                                         AS total_orders,
      coalesce(sum(total), 0)                                               AS total_revenue,
      count(*) FILTER (WHERE created_at > now() - interval '30 days')::int AS orders_last_30d,
      max(created_at)                                                       AS last_order_at
    FROM orders
    WHERE status != 'cancelled'
    GROUP BY store_id
  ),
  enriched AS (
    -- Join stores with their aggregated order stats once.
    SELECT
      s.id,
      s.name,
      s.slug,
      s.is_active,
      s.created_at,
      coalesce(sos.total_orders,    0) AS total_orders,
      coalesce(sos.total_revenue,   0) AS total_revenue,
      coalesce(sos.orders_last_30d, 0) AS orders_last_30d,
      sos.last_order_at
    FROM stores s
    LEFT JOIN store_order_stats sos ON sos.store_id = s.id
  )
  SELECT jsonb_build_object(
    -- ── Aggregate stats for summary cards and alerts ─────────────
    'stats', (
      SELECT jsonb_build_object(
        'total_stores',                    count(*),
        'active_stores',                   count(*) FILTER (WHERE is_active = true),
        'inactive_stores',                 count(*) FILTER (WHERE is_active = false),
        'new_stores_this_month',           count(*) FILTER (WHERE created_at >= date_trunc('month', now())),
        'stores_without_orders',           count(*) FILTER (WHERE total_orders = 0),
        'stores_without_recent_activity',  count(*) FILTER (WHERE orders_last_30d = 0),
        'platform_total_orders',           coalesce(sum(total_orders),  0),
        'platform_total_revenue',          coalesce(sum(total_revenue), 0)
      )
      FROM enriched
    ),

    -- ── Top 5 new stores this month (for "Tiendas nuevas" card) ──
    'recent_new_stores', (
      SELECT coalesce(jsonb_agg(t ORDER BY t.created_at DESC), '[]'::jsonb)
      FROM (
        SELECT id, name, slug, created_at, total_orders
        FROM enriched
        WHERE created_at >= date_trunc('month', now())
        ORDER BY created_at DESC
        LIMIT 5
      ) t
    ),

    -- ── Top 5 stores with no activity in 30 days (to review) ─────
    -- Sort: zero-order stores first, then by oldest last_order_at,
    -- then by created_at ASC as a stable tiebreaker.
    'stores_to_review', (
      SELECT coalesce(jsonb_agg(t), '[]'::jsonb)
      FROM (
        SELECT
          id,
          name,
          slug,
          created_at,
          last_order_at,
          (total_orders > 0) AS has_orders
        FROM enriched
        WHERE orders_last_30d = 0
        ORDER BY
          CASE WHEN total_orders = 0 THEN 0 ELSE 1 END ASC,
          last_order_at ASC NULLS FIRST,
          created_at ASC
        LIMIT 5
      ) t
    )
  );
$$;

-- Restrict execution to service_role only.
-- anon and authenticated must never be able to call this directly.
REVOKE EXECUTE ON FUNCTION get_admin_overview() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION get_admin_overview() FROM authenticated;
GRANT  EXECUTE ON FUNCTION get_admin_overview() TO service_role;


-- ████████████████████████████████████████████████████████████████
-- migrations/016_admin_stores_rpc.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- Migration 016: Admin stores RPC (filtered, sorted, paginated)
-- ================================================================
-- Purpose:
--   Replace the double full-table fetch (all stores + all orders)
--   in admin/stores/page.tsx with a single parametric SQL function
--   that handles search, filtering, sorting and pagination entirely
--   in the database.
--
-- Why a function is necessary (not just .range()):
--   · "activity" filters (no-orders, no-recent, recent) require a
--     JOIN with aggregated order data — impossible with the Supabase
--     JS query builder alone.
--   · "orders" and "revenue" sort options need GROUP BY aggregation.
--     Paginating first and then sorting in JS would sort only the
--     current page, breaking the feature entirely.
--
-- Return shape:
--   {
--     totals:         { total_stores, active_stores, inactive_stores,
--                       no_orders_stores, no_recent_stores }   -- always ALL stores
--     filtered_count: number                                   -- for subtitle + pages
--     stores:         StoreRow[]                               -- current page
--   }
--
-- Design decisions (same rationale as migration 015):
--   · SECURITY INVOKER + REVOKE/GRANT — service_role already bypasses RLS.
--   · SET search_path = public — prevents search-path injection.
--   · RETURNS jsonb — binary, consistent with PostgREST internals.
--   · status != 'cancelled' — safe; orders.status is NOT NULL + CHECK.
--   · "new store" = created_at >= date_trunc('month', now()) (calendar month).
--   · Dynamic sort via multiple CASE expressions — each activates one
--     sort criterion; the others evaluate to NULL (NULLS LAST = ignored).
--     Timestamps converted to epoch so all numeric cases share a type.
--   · id as final tiebreaker — deterministic on exact-timestamp ties.
--
-- Caller:  Server-only via createAdminClient() (service_role key).
-- ================================================================

CREATE OR REPLACE FUNCTION get_admin_stores(
  p_q         text  DEFAULT NULL,
  p_status    text  DEFAULT 'all',
  p_segment   text  DEFAULT 'all',
  p_activity  text  DEFAULT 'all',
  p_sort      text  DEFAULT 'newest',
  p_page      int   DEFAULT 1,
  p_page_size int   DEFAULT 25
)
RETURNS jsonb
LANGUAGE sql
SET search_path = public
AS $$
  WITH store_order_stats AS (
    -- Single-pass aggregation of all non-cancelled orders.
    SELECT
      store_id,
      count(*)::int                                                          AS total_orders,
      coalesce(sum(total), 0)                                                AS total_revenue,
      count(*) FILTER (WHERE created_at > now() - interval '30 days')::int  AS orders_last_30d,
      max(created_at)                                                        AS last_order_at
    FROM orders
    WHERE status != 'cancelled'
    GROUP BY store_id
  ),
  enriched AS (
    -- Join stores with their order stats once. All order columns
    -- coalesce to 0/NULL so downstream CTEs never see NULLs for counts.
    SELECT
      s.id,
      s.name,
      s.slug,
      s.plan,
      s.is_active,
      s.created_at,
      coalesce(sos.total_orders,    0)  AS total_orders,
      coalesce(sos.total_revenue,   0)  AS total_revenue,
      coalesce(sos.orders_last_30d, 0)  AS orders_last_30d,
      sos.last_order_at,                -- NULL = store has no orders (intentional)
      (s.created_at >= date_trunc('month', now())) AS is_new_store
    FROM stores s
    LEFT JOIN store_order_stats sos ON sos.store_id = s.id
  ),
  -- ── Global totals (always over ALL stores, never the filtered subset) ──
  global_totals AS (
    SELECT
      count(*)::int                                           AS total_stores,
      count(*) FILTER (WHERE is_active = true)::int          AS active_stores,
      count(*) FILTER (WHERE is_active = false)::int         AS inactive_stores,
      count(*) FILTER (WHERE total_orders    = 0)::int       AS no_orders_stores,
      count(*) FILTER (WHERE orders_last_30d = 0)::int       AS no_recent_stores
    FROM enriched
  ),
  -- ── Apply all active filters ──────────────────────────────────────────
  filtered AS (
    SELECT *
    FROM enriched
    WHERE
      -- Text search (name or slug, case-insensitive)
      (p_q IS NULL OR p_q = ''
        OR name ILIKE '%' || p_q || '%'
        OR slug ILIKE '%' || p_q || '%')
      -- Status filter
      AND (p_status = 'all'
        OR (p_status = 'active'   AND is_active = true)
        OR (p_status = 'inactive' AND is_active = false))
      -- Segment filter
      AND (p_segment = 'all'
        OR (p_segment = 'new' AND is_new_store = true))
      -- Activity filter
      AND (p_activity = 'all'
        OR (p_activity = 'no-orders' AND total_orders    = 0)
        OR (p_activity = 'no-recent' AND orders_last_30d = 0)
        OR (p_activity = 'recent'    AND orders_last_30d > 0))
  ),
  -- ── Count filtered results (before pagination) ───────────────────────
  filtered_count AS (
    SELECT count(*)::int AS n FROM filtered
  ),
  -- ── Sort and paginate ─────────────────────────────────────────────────
  -- Dynamic sort: each CASE evaluates to the sort column value for the
  -- matching p_sort, and to NULL for all others. NULLS LAST ensures
  -- inactive cases don't affect the order. All timestamp columns are
  -- cast to epoch (numeric) so their CASE expressions share a type with
  -- the other numeric sorts and can safely coexist in the same ORDER BY.
  paginated AS (
    SELECT *
    FROM filtered
    ORDER BY
      CASE WHEN p_sort = 'newest'     THEN extract(epoch FROM created_at)    END DESC NULLS LAST,
      CASE WHEN p_sort = 'oldest'     THEN extract(epoch FROM created_at)    END ASC  NULLS LAST,
      CASE WHEN p_sort = 'orders'     THEN total_orders::numeric             END DESC NULLS LAST,
      CASE WHEN p_sort = 'revenue'    THEN total_revenue                     END DESC NULLS LAST,
      CASE WHEN p_sort = 'last-order' THEN extract(epoch FROM last_order_at) END DESC NULLS LAST,
      CASE WHEN p_sort = 'name'       THEN name                              END ASC  NULLS LAST,
      id  -- deterministic tiebreaker for ties on the active sort column
    LIMIT  p_page_size
    OFFSET (p_page - 1) * p_page_size
  )
  SELECT jsonb_build_object(
    'totals',         to_jsonb((SELECT gt FROM global_totals gt)),
    'filtered_count', (SELECT n FROM filtered_count),
    'stores',         coalesce(
                        (SELECT jsonb_agg(to_jsonb(p)) FROM paginated p),
                        '[]'::jsonb
                      )
  );
$$;

-- Restrict execution to service_role only.
REVOKE EXECUTE ON FUNCTION get_admin_stores(text, text, text, text, text, int, int) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION get_admin_stores(text, text, text, text, text, int, int) FROM authenticated;
GRANT  EXECUTE ON FUNCTION get_admin_stores(text, text, text, text, text, int, int) TO service_role;


-- ████████████████████████████████████████████████████████████████
-- migrations/017_rls_audit_fixes.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 017: Correcciones de la auditoría de RLS
-- ================================================================
-- Hallazgos corregidos acá:
--
--   1. get_admin_overview() y get_admin_stores(...) son ejecutables por
--      el rol `anon`, es decir por cualquiera que tenga la clave pública
--      (que viaja en el bundle del navegador).
--
--      Causa: las migraciones 015 y 016 hacen
--          REVOKE ... FROM PUBLIC;
--          REVOKE ... FROM authenticated;
--      pero NO revocan de `anon`. Supabase concede EXECUTE sobre las
--      funciones del esquema public a anon/authenticated/service_role por
--      privilegios por defecto, y esa concesión directa NO se elimina al
--      revocar de PUBLIC. El rol `anon` quedó con el permiso.
--
--      Las dos funciones son SECURITY INVOKER, así que RLS igual limita
--      lo que devuelven: no filtran pedidos ni clientes. Lo que sí
--      exponen es el panorama de la plataforma (cantidad de tiendas,
--      listado con fechas de alta y actividad). Es defensa en profundidad
--      que falló, no una fuga de datos privados.
--
--   2. admin_actions_log es legible y escribible por CUALQUIER usuario
--      autenticado: la política usa `auth.uid() IS NOT NULL`. Cualquier
--      dueño de tienda podía leer el historial de acciones del admin de
--      la plataforma e insertar entradas falsas.
--
--      La app solo escribe esa tabla con el cliente de service_role
--      (src/app/admin/stores/actions.ts), que saltea RLS. Así que sacar
--      las políticas no rompe nada.
--
-- Idempotente: se puede correr más de una vez sin efecto adicional.
-- ================================================================


-- ── 1. REVOCAR LOS RPC DE ADMIN DEL ROL anon ────────────────────
-- Se recorre pg_proc para cubrir todas las sobrecargas, porque la firma
-- desplegada de get_admin_stores no coincide con la de la migración 016.

DO $$
DECLARE
  f record;
BEGIN
  FOR f IN
    SELECT
      p.oid::regprocedure AS firma
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname IN ('get_admin_overview', 'get_admin_stores')
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', f.firma);
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM anon', f.firma);
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM authenticated', f.firma);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f.firma);
    RAISE NOTICE 'Permisos corregidos en %', f.firma;
  END LOOP;
END $$;


-- ── 2. admin_actions_log: SOLO service_role ─────────────────────
-- Sin políticas, RLS niega todo a anon y authenticated. service_role
-- saltea RLS, así que el panel de admin sigue funcionando igual.

DROP POLICY IF EXISTS "Authenticated users can view admin action logs" ON public.admin_actions_log;
DROP POLICY IF EXISTS "Authenticated users can insert logs" ON public.admin_actions_log;

ALTER TABLE public.admin_actions_log ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.admin_actions_log IS
  'Historial de acciones del super admin. Sin políticas RLS a propósito: '
  'solo se accede con el cliente de service_role desde el servidor. '
  'No agregar políticas para `authenticated` sin restringir a super admin.';


-- ── 3. ELIMINAR LA SOBRECARGA VIEJA DEL CHECKOUT ────────────────
-- `create_order_and_deduct_stock` existe DOS veces en la base:
--
--   · la de supabase/schema.sql, con 9 parámetros, sin cupón y sin
--     vincular el pedido a un registro de `customers`;
--   · la de la migración 008, con 15 parámetros, que es la que usa la app
--     (src/lib/hooks/useCheckoutLogic.ts y ManualOrderForm.tsx).
--
-- En Postgres conviven como sobrecargas: la migración 008 hizo DROP de una
-- firma de 14 parámetros que no era la vieja, así que nunca la eliminó.
-- Verificado contra la base: las dos responden.
--
-- La vieja es alcanzable por cualquiera con la clave pública y crea pedidos
-- sin cliente asociado y sin contar el uso del cupón. Ningún endurecimiento
-- futuro de la versión buena la alcanza. Se elimina.
--
-- Comprobado antes de borrar: la app nunca la llama. El checkout del
-- storefront manda p_payment_method, p_shipping_method y p_coupon_code, y el
-- pedido manual manda p_phone_country_code; ambos resuelven a la de 15.

DROP FUNCTION IF EXISTS public.create_order_and_deduct_stock(
  UUID,     -- p_store_id
  TEXT,     -- p_customer_name
  TEXT,     -- p_customer_phone
  TEXT,     -- p_customer_email
  TEXT,     -- p_customer_address
  TEXT,     -- p_customer_notes
  JSONB,    -- p_items
  NUMERIC,  -- p_subtotal
  NUMERIC   -- p_total
);


-- ████████████████████████████████████████████████████████████████
-- migrations/018_tracking_token_default.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 018: tracking_token sin valor por defecto rompe el checkout
-- ================================================================
-- La migración 009 agregó la columna:
--
--   ALTER TABLE public.orders
--     ADD COLUMN IF NOT EXISTS tracking_token text,   -- sin DEFAULT
--   ...
--   ALTER TABLE public.orders
--     ALTER COLUMN tracking_token SET NOT NULL;
--
-- Rellenó los pedidos existentes y puso la columna NOT NULL, pero NO le
-- dio un valor por defecto y NO actualizó create_order_and_deduct_stock,
-- que es de la migración 008 y por lo tanto anterior.
--
-- Ese INSERT no menciona tracking_token. Sin default, el valor es NULL y
-- la restricción NOT NULL aborta la transacción:
--
--   23502: null value in column "tracking_token" of relation "orders"
--          violates not-null constraint
--
-- Es decir: desde que se aplicó la 009, NINGÚN pedido puede crearse.
-- Ni desde el checkout de la tienda ni desde el pedido manual del
-- dashboard, porque los dos pasan por el mismo RPC.
--
-- Comprobado contra la base llamando al RPC con un producto inexistente:
-- el INSERT del pedido falla antes de llegar a validar el producto.
--
-- El arreglo va en la columna y no en la función para que cubra también
-- cualquier INSERT directo con service_role.
-- ================================================================

ALTER TABLE public.orders
  ALTER COLUMN tracking_token
  SET DEFAULT lower(replace(gen_random_uuid()::text, '-', ''));

-- Red de seguridad: si quedó alguna fila en NULL de antes, se rellena.
UPDATE public.orders
SET tracking_token = lower(replace(gen_random_uuid()::text, '-', ''))
WHERE tracking_token IS NULL;

COMMENT ON COLUMN public.orders.tracking_token IS
  'Token público de seguimiento del pedido. Tiene DEFAULT porque '
  'create_order_and_deduct_stock no lo setea en su INSERT; sin el default '
  'la restricción NOT NULL hace fallar todo el checkout.';


-- ████████████████████████████████████████████████████████████████
-- migrations/019_low_stock_threshold.sql
-- ████████████████████████████████████████████████████████████████

-- ================================================================
-- MIGRATION 019: Umbral de stock bajo configurable
-- ================================================================
-- El dashboard de Inventario consideraba "stock bajo" todo producto con 5
-- unidades o menos, un número escrito a mano en cinco lugares del código. Para
-- un producto que se vende de a 50, 5 no es "bajo": ya es tarde.
--
-- Pasa a ser por tienda. Default 5, que es el comportamiento que había, así que
-- aplicar esta migración no cambia nada hasta que la tienda elija otro número.
--
-- El código lee la columna con respaldo en 5 (`low_stock_threshold ?? 5`), así
-- que Inventario funciona igual antes y después de aplicar esto; lo único que
-- no anda hasta aplicarla es guardar un umbral distinto.
-- ================================================================

ALTER TABLE public.store_settings
ADD COLUMN IF NOT EXISTS low_stock_threshold integer NOT NULL DEFAULT 5;

-- Un umbral negativo no significa nada y 0 dejaría "stock bajo" vacío para
-- siempre; el tope alto es para que un dedo pesado no escriba 1000000.
ALTER TABLE public.store_settings
DROP CONSTRAINT IF EXISTS store_settings_low_stock_threshold_check;

ALTER TABLE public.store_settings
ADD CONSTRAINT store_settings_low_stock_threshold_check
CHECK (low_stock_threshold >= 1 AND low_stock_threshold <= 9999);


-- ████████████████████████████████████████████████████████████████
-- src/lib/sql/phase3_announcements.ts (anuncios de plataforma)
-- ████████████████████████████████████████████████████████████████

-- Table: platform_announcements
CREATE TABLE IF NOT EXISTS public.platform_announcements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    content TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'info' CHECK (type IN ('info', 'warning', 'success', 'error')),
    is_published BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- RLS Policies
ALTER TABLE public.platform_announcements ENABLE ROW LEVEL SECURITY;

-- Everyone can read published announcements
CREATE POLICY "Public can view published announcements" 
ON public.platform_announcements FOR SELECT 
USING (is_published = true);

-- Only Super Admins can manage all announcements
CREATE POLICY "Super Admins can manage announcements" 
ON public.platform_announcements FOR ALL 
USING (
  (auth.jwt() -> 'user_metadata' ->> 'is_super_admin')::boolean = true
)
WITH CHECK (
  (auth.jwt() -> 'user_metadata' ->> 'is_super_admin')::boolean = true
);


-- ████████████████████████████████████████████████████████████████
-- src/lib/sql/phase5_support.ts (tickets de soporte)
-- ████████████████████████████████████████████████████████████████

-- Phase 5: Support Tickets Table
CREATE TABLE public.support_tickets (
    id UUID DEFAULT extensions.uuid_generate_v4() PRIMARY KEY,
    store_id UUID REFERENCES public.stores(id) ON DELETE CASCADE,
    subject TEXT NOT NULL,
    message TEXT NOT NULL,
    status TEXT DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
    admin_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- RLS Enforcement
ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;

-- Dueños pueden ver sus propios tickets
CREATE POLICY "Dueños pueden ver sus propios tickets" 
ON public.support_tickets FOR SELECT 
USING (store_id IN (SELECT id FROM public.stores WHERE owner_id = auth.uid()));

-- Dueños pueden crear tickets
CREATE POLICY "Dueños pueden crear tickets" 
ON public.support_tickets FOR INSERT 
WITH CHECK (store_id IN (SELECT id FROM public.stores WHERE owner_id = auth.uid()));

-- Super Admins (bypassing via Admin checks in Next.js, 
-- but we allow generic reading if needed via true, 
-- ideally restricted via a custom auth function in production)
-- For MVP, Super Admin actions are performed securely server-side bypassing RLS using service_role proxy,
-- or by allowing public select if auth logic handles it.
-- Let's keep it simple: 
CREATE POLICY "Public read bypass for Admins" 
ON public.support_tickets FOR ALL 
USING (true)
WITH CHECK (true);


-- ████████████████████████████████████████████████████████████████
-- audit_logs (solo en producción; recreada por paridad, sin uso en la app)
-- ████████████████████████████████████████████████████████████████

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id uuid PRIMARY KEY NOT NULL DEFAULT gen_random_uuid(),
  admin_id uuid NOT NULL,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid,
  metadata jsonb,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;


-- ████████████████████████████████████████████████████████████████
-- Final: recargar el esquema de la API
-- ████████████████████████████████████████████████████████████████

NOTIFY pgrst, 'reload schema';

SELECT 'Base de desarrollo creada' AS resultado, count(*) AS tablas
FROM information_schema.tables WHERE table_schema = 'public';
