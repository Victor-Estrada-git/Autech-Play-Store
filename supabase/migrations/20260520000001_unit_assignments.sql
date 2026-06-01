-- ============================================================
-- AUTECH — Migración: Asignaciones de Unidades + Notificaciones Push
-- Fecha: 2026-05-20
-- ============================================================

-- ── 1. Tabla de asignaciones de unidades ─────────────────────────────────────
-- Reemplaza el simple array enabled_units del grupo por un modelo rico
-- que admite: fecha límite, soft-disable, temas específicos y estado.
--
-- ESTADO DE ASIGNACIÓN:
--   active   → visible para el alumno, aceptando progreso
--   expired  → fecha límite pasada (auto), no visible pero datos conservados
--   disabled → deshabilitada manualmente por el profesor
--   archived → eliminación lógica, nunca se borra físicamente

CREATE TABLE IF NOT EXISTS public.unit_assignments (
  id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id        UUID        NOT NULL REFERENCES public.grupos(id) ON DELETE CASCADE,
  unit_index      SMALLINT    NOT NULL CHECK (unit_index BETWEEN 0 AND 8),
  -- Temas habilitados dentro de la unidad (null = todos los temas)
  enabled_topics  SMALLINT[]  DEFAULT NULL,
  status          TEXT        NOT NULL DEFAULT 'active'
                    CHECK (status IN ('active', 'expired', 'disabled', 'archived')),
  -- Fecha límite (null = sin límite)
  deadline        TIMESTAMPTZ DEFAULT NULL,
  -- Metadatos de auditoría
  assigned_by     UUID        REFERENCES public.users(id) ON DELETE SET NULL,
  assigned_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Notas opcionales del profesor
  notes           TEXT        DEFAULT NULL,

  -- Un grupo solo puede tener una asignación activa/expirada por unidad
  -- (puede haber múltiples archivadas como historial)
  CONSTRAINT uq_group_unit_active
    EXCLUDE USING btree (group_id WITH =, unit_index WITH =)
    WHERE (status NOT IN ('archived'))
);

-- Índices de consulta frecuente
CREATE INDEX IF NOT EXISTS idx_ua_group_id ON public.unit_assignments(group_id);
CREATE INDEX IF NOT EXISTS idx_ua_status   ON public.unit_assignments(status);
CREATE INDEX IF NOT EXISTS idx_ua_deadline ON public.unit_assignments(deadline)
  WHERE deadline IS NOT NULL;

-- ── 2. Función para expirar automáticamente asignaciones vencidas ────────────
-- Se llama desde un cron job de pg_cron o desde la app al cargar.
CREATE OR REPLACE FUNCTION public.expire_unit_assignments()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  affected INTEGER;
BEGIN
  UPDATE public.unit_assignments
  SET    status     = 'expired',
         updated_at = now()
  WHERE  status    = 'active'
  AND    deadline  IS NOT NULL
  AND    deadline  <  now();

  GET DIAGNOSTICS affected = ROW_COUNT;
  RETURN affected;
END;
$$;

-- ── 3. Trigger: actualizar updated_at automáticamente ────────────────────────
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ua_updated_at ON public.unit_assignments;
CREATE TRIGGER trg_ua_updated_at
  BEFORE UPDATE ON public.unit_assignments
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ── 4. Tabla de tokens push (FCM/APNs) ───────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.push_tokens (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID        NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  token       TEXT        NOT NULL,
  platform    TEXT        NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  is_active   BOOLEAN     NOT NULL DEFAULT true,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Un usuario puede tener múltiples dispositivos, pero el mismo token solo una vez
  UNIQUE (token)
);

CREATE INDEX IF NOT EXISTS idx_pt_user_id  ON public.push_tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_pt_active   ON public.push_tokens(user_id) WHERE is_active;

DROP TRIGGER IF EXISTS trg_pt_updated_at ON public.push_tokens;
CREATE TRIGGER trg_pt_updated_at
  BEFORE UPDATE ON public.push_tokens
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ── 5. Tabla de historial de notificaciones ───────────────────────────────────
CREATE TABLE IF NOT EXISTS public.notification_log (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID        REFERENCES public.users(id) ON DELETE SET NULL,
  type        TEXT        NOT NULL,   -- new_assignment, expired, rehab, reminder
  title       TEXT        NOT NULL,
  body        TEXT        NOT NULL,
  data        JSONB       DEFAULT '{}',
  sent_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  status      TEXT        NOT NULL DEFAULT 'sent'
                CHECK (status IN ('sent', 'failed', 'pending'))
);

CREATE INDEX IF NOT EXISTS idx_nl_user_id ON public.notification_log(user_id);
CREATE INDEX IF NOT EXISTS idx_nl_type    ON public.notification_log(type);

-- ── 6. RLS: Row Level Security ────────────────────────────────────────────────
ALTER TABLE public.unit_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.push_tokens      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_log ENABLE ROW LEVEL SECURITY;

-- Profesores: ven y modifican asignaciones de sus grupos
CREATE POLICY ua_professor_manage ON public.unit_assignments
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.grupos g
      WHERE g.id = unit_assignments.group_id
      AND   g.docente_id = auth.uid()
    )
  );

-- Alumnos: solo leen asignaciones activas de sus grupos
CREATE POLICY ua_student_read ON public.unit_assignments
  FOR SELECT TO authenticated
  USING (
    status = 'active'
    AND EXISTS (
      SELECT 1 FROM public.group_members gm
      WHERE gm.group_id   = unit_assignments.group_id
      AND   gm.student_id = auth.uid()
    )
  );

-- Tokens: cada usuario gestiona los suyos
CREATE POLICY pt_own ON public.push_tokens
  FOR ALL TO authenticated
  USING (user_id = auth.uid());

-- Notificaciones: cada usuario ve las suyas
CREATE POLICY nl_own ON public.notification_log
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- Admin: acceso total
CREATE POLICY ua_admin ON public.unit_assignments
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.users u
      WHERE u.id = auth.uid() AND u.role = 'admin'
    )
  );
