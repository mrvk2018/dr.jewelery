-- 094: Фасет категории без products.notes; подвески/кольца без ложных срабатываний; очистка notes='Кольцо'.
BEGIN;

CREATE OR REPLACE FUNCTION public.product_facet_category_blob(p public.products)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT lower(
    coalesce(p.category, '') || ' ' ||
    coalesce(p.name::text, '') || ' ' ||
    coalesce(p.description::text, '') || ' ' ||
    coalesce(p."insert", '') || ' ' ||
    coalesce(p.gem_inserts::text, '')
  );
$$;

COMMENT ON FUNCTION public.product_facet_category_blob(public.products) IS
  'Текст для чипов категории (без notes — только бирка/поиск).';

CREATE OR REPLACE FUNCTION public.showroom_category_facet_match(
  p public.products,
  facet text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
PARALLEL SAFE
AS $$
DECLARE
  c text;
  blob text;
  n_ru text;
  n_ko text;
  f text;
BEGIN
  c := lower(btrim(coalesce(p.category, '')));
  blob := public.facet_homoglyph_normalize(public.product_facet_category_blob(p));
  n_ru := btrim(coalesce(p.name->>'ru', ''));
  n_ko := btrim(coalesce(p.name->>'ko', ''));
  f := lower(btrim(coalesce(facet, '')));
  IF f = '' THEN
    RETURN false;
  END IF;

  CASE f
    WHEN 'кольцо' THEN
      IF c ~ '(серьг|браслет|цеп|колье|брош|пирсинг|гайтан|подвес)'
         AND c !~ 'кольц' THEN
        RETURN false;
      END IF;
      RETURN c LIKE '%кольц%'
        OR n_ru ILIKE 'Кольц%'
        OR n_ko ILIKE 'Кольц%'
        OR n_ru ILIKE 'Обручаль%'
        OR n_ko ILIKE 'Обручаль%'
        OR blob LIKE '%обручаль%';

    WHEN 'серьги' THEN
      RETURN blob ~ '(серьг|пусс?ет|гвозд|кафф|конго|продёв|продев)';

    WHEN 'цепь' THEN
      RETURN c LIKE '%цеп%' OR blob LIKE '%цеп%';

    WHEN 'подвески', 'подвеска' THEN
      IF c ~ '(серьг|кольц|браслет|цеп|колье|брош|пирсинг|гайтан)' THEN
        RETURN false;
      END IF;
      RETURN c LIKE '%подвес%'
        OR c LIKE '%крест%'
        OR c LIKE '%икон%'
        OR n_ru ILIKE 'Подвес%'
        OR n_ko ILIKE 'Подвес%'
        OR n_ru ILIKE 'Кулон%'
        OR n_ko ILIKE 'Кулон%'
        OR n_ru ILIKE 'Крест%'
        OR n_ko ILIKE 'Крест%'
        OR n_ru ILIKE 'Икон%'
        OR n_ko ILIKE 'Икон%';

    WHEN 'крест' THEN
      RETURN c LIKE '%крест%' OR blob LIKE '%крест%';

    WHEN 'колье' THEN
      RETURN c LIKE '%колье%' OR blob LIKE '%колье%';

    WHEN 'браслет' THEN
      RETURN c LIKE '%браслет%' OR blob LIKE '%браслет%';

    WHEN 'браслет (женский)' THEN
      RETURN c LIKE '%браслет (женский)%' OR blob LIKE '%браслет (женский)%'
        OR (c LIKE '%браслет%' AND c LIKE '%жен%')
        OR (blob LIKE '%браслет%' AND blob LIKE '%жен%');

    WHEN 'браслет (мужской)' THEN
      RETURN c LIKE '%браслет (мужский)%' OR blob LIKE '%браслет (мужской)%'
        OR (c LIKE '%браслет%' AND c LIKE '%муж%')
        OR (blob LIKE '%браслет%' AND blob LIKE '%муж%');

    WHEN 'пирсинг' THEN
      RETURN c LIKE '%пирсинг%' OR blob LIKE '%пирсинг%';

    WHEN 'гайтан' THEN
      RETURN c LIKE '%гайтан%' OR blob LIKE '%гайтан%';

    WHEN 'брошь' THEN
      RETURN c LIKE '%брош%' OR blob LIKE '%брош%';

    ELSE
      RETURN c LIKE '%' || f || '%' OR blob LIKE '%' || f || '%';
  END CASE;
END;
$$;

COMMENT ON FUNCTION public.showroom_category_facet_match(public.products, text) IS
  'Чип категории: без notes; подвески/кольца без ложных подстрок в name.';

UPDATE public.products
SET notes = NULL,
    updated_at = now()
WHERE btrim(coalesce(notes, '')) = 'Кольцо';

COMMIT;