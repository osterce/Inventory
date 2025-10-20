-- SQL script to create products, inventory, employees and employee_warehouses
-- Intended for Supabase/Postgres. Run in Supabase SQL editor or psql.

-- 1) Products
CREATE TABLE IF NOT EXISTS public.products (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  price NUMERIC DEFAULT 0,
  sku TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- 2) Warehouses (if not present; app already creates locally but ensure remote exists)
CREATE TABLE IF NOT EXISTS public.warehouses (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  branch_id TEXT NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- 3) Inventory: product quantities per warehouse
CREATE TABLE IF NOT EXISTS public.inventory (
  id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL,
  warehouse_id TEXT NOT NULL,
  quantity INTEGER DEFAULT 0,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  CONSTRAINT fk_inventory_product FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE,
  CONSTRAINT fk_inventory_warehouse FOREIGN KEY (warehouse_id) REFERENCES public.warehouses(id) ON DELETE CASCADE
);

-- 4) Employees
CREATE TABLE IF NOT EXISTS public.employees (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  role_id TEXT,
  branch_id TEXT NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  CONSTRAINT fk_employee_branch FOREIGN KEY (branch_id) REFERENCES public.branches(id) ON DELETE SET NULL
);

-- 5) Employee <-> Warehouse mapping (many-to-many)
CREATE TABLE IF NOT EXISTS public.employee_warehouses (
  employee_id TEXT NOT NULL,
  warehouse_id TEXT NOT NULL,
  PRIMARY KEY (employee_id, warehouse_id),
  CONSTRAINT fk_ew_employee FOREIGN KEY (employee_id) REFERENCES public.employees(id) ON DELETE CASCADE,
  CONSTRAINT fk_ew_warehouse FOREIGN KEY (warehouse_id) REFERENCES public.warehouses(id) ON DELETE CASCADE
);

-- 6) Trigger helpers for updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Attach trigger to tables that have updated_at
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'set_updated_at_products') THEN
    CREATE TRIGGER set_updated_at_products
    BEFORE UPDATE ON public.products
    FOR EACH ROW
    EXECUTE PROCEDURE public.set_updated_at();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'set_updated_at_warehouses') THEN
    CREATE TRIGGER set_updated_at_warehouses
    BEFORE UPDATE ON public.warehouses
    FOR EACH ROW
    EXECUTE PROCEDURE public.set_updated_at();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'set_updated_at_inventory') THEN
    CREATE TRIGGER set_updated_at_inventory
    BEFORE UPDATE ON public.inventory
    FOR EACH ROW
    EXECUTE PROCEDURE public.set_updated_at();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'set_updated_at_employees') THEN
    CREATE TRIGGER set_updated_at_employees
    BEFORE UPDATE ON public.employees
    FOR EACH ROW
    EXECUTE PROCEDURE public.set_updated_at();
  END IF;
END;
$$;

-- 7) Minimal development-friendly RLS policies (ADJUST for production!)
-- Enable RLS on these tables if you want to enforce row-level security via policies.
-- The following is permissive (allows authenticated users to insert/update/select/delete their own rows if you adapt conditions).

-- Example for employees: allow authenticated users to select
-- ALTER TABLE public.employees ENABLE ROW LEVEL SECURITY;
-- CREATE POLICY "employees_select" ON public.employees FOR SELECT USING (true);

-- NOTE: Review and tighten RLS before deploying to production.

-- 8) Indexes
CREATE INDEX IF NOT EXISTS idx_inventory_product ON public.inventory(product_id);
CREATE INDEX IF NOT EXISTS idx_inventory_warehouse ON public.inventory(warehouse_id);
CREATE INDEX IF NOT EXISTS idx_products_sku ON public.products(sku);
CREATE INDEX IF NOT EXISTS idx_employees_branch ON public.employees(branch_id);

-- End of script
