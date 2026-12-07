-- Osobní mapy – přátelé už NEvidí automaticky tvoje místa
-- Uvidí jen to, co jim sám pošleš přes Sdílet, nebo co dáš do společného seznamu.
drop policy if exists places_select_friends on public.places;
notify pgrst, 'reload schema';
